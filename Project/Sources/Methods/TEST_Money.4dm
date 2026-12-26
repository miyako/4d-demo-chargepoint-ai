// Month-end: exceptions, billing, idempotence, payments, credit notes, energy reconciliation.
#DECLARE($r : Object; $now : Integer) : Object
var $me : Text:="test"
var $from : Integer:=cs.Clock.me.monthStart($now; -1)
var $to : Integer:=cs.Clock.me.monthStart($now; 0)
var $x : Object
var $held : Collection:=cs.Billing.me.exceptions($from; $to)
TEST_Check($r; "billing: meter, power and contract exceptions are held"; ($held.query("why = :1"; "Meter@").length=2) && ($held.query("why = :1"; "Too much@").length=1) && ($held.query("customer = :1"; "Kestrel@").length>5); String($held.length))
TEST_Check($r; "billing: the current month cannot be billed"; Not(cs.Billing.me.run($to; cs.Clock.me.monthStart($now; 1); $now; $me).success); "")
TEST_Check($r; "billing: release needs a reason"; Not(cs.Billing.me.releaseAll([$held[0].id]; ""; $now; $me).success); "")
TEST_Check($r; "tour: the lapsed contract is chosen, not an earlier bad reading"; cs.Tour.me.lapsed([{id: 1; customer: "Kestrel Couriers"; why: "Meters show 12 kWh, session 19 kWh; Contract C-0007 was not in force"}; {id: 2; customer: "Kestrel Couriers"; why: "Contract C-0007 was not in force"}]).id=2; "")
var $plan : Object:=cs.Billing.me.preview($from; $to)
var $count : Integer:=ds.Invoice.all().length
$x:=cs.Billing.me.run($from; $to; $now; $me)
TEST_Check($r; "billing: one invoice per customer in the preview"; $x.success && ((ds.Invoice.all().length-$count)=$plan.customers.length); String($x.message))
$x:=cs.Billing.me.run($from; $to; $now; $me)
TEST_Check($r; "billing: running the month again issues nothing"; $x.success && ($x.invoices=0) && ((ds.Invoice.all().length-$count)=$plan.customers.length); String($x.message))
TEST_Check($r; "billing: held sessions stay unbilled"; ds.ChargingSession.query("ID in :1 and status = :2"; $held.extract("id"); "Completed").length=$held.length; "")
var $bad : Integer:=0
var $i : cs.InvoiceEntity
For each ($i; ds.Invoice.all())
	var $lines : Real:=Round($i.lines.sum("amount"); 2)
	var $fees : Real:=Num($i.lines.query("unit = :1"; "month").sum("amount"))
	$bad+=($lines#$i.netAmount) ? 1 : 0
	$bad+=(Round($i.netAmount*1.2; 2)#$i.totalAmount) ? 1 : 0
	$bad+=(Abs(($i.sessions.sum("amount")+$fees)-$i.netAmount)>0.005) ? 1 : 0
End for each
TEST_Check($r; "billing: lines, sessions, VAT and total agree on every invoice"; $bad=0; String($bad)+" of "+String(ds.Invoice.all().length))
var $ids : Collection:=$held.query("customer = :1"; "Kestrel@").extract("id")
$x:=cs.Billing.me.releaseAll($ids; "Renewed"; $now; $me)
$x:=cs.Billing.me.run($from; $to; $now; $me)
var $kestrel : cs.InvoiceEntity:=ds.Invoice.query("customer.name = :1 and periodFromMin = :2"; "Kestrel@"; $from).orderBy("ID desc").first()
TEST_Check($r; "billing: released sessions are billed, the monthly fee is not charged twice"; ($x.invoices=1) && ($kestrel.sessions.length=$ids.length) && ($kestrel.lines.query("unit = :1"; "month").length=0); String($x.message))
var $links : Collection:=ds.InvoiceSession.query("invoice.status # :1"; "Credited").extract("sessionID")
TEST_Check($r; "billing: no session on two live invoices"; $links.length=$links.distinct().length; String($links.length))
// ---- payments
TEST_Check($r; "payment: more than the balance is refused"; Not(cs.Billing.me.pay($kestrel; $kestrel.totalAmount+1; "Card"; $now; $me).success); "")
$x:=cs.Billing.me.pay($kestrel; 10; "Card"; $now; $me)
$kestrel.reload()
TEST_Check($r; "payment: a part payment keeps the invoice open"; ($kestrel.status="Issued") && ($kestrel.balance=Round($kestrel.totalAmount-10; 2)); String($kestrel.balance))
TEST_Check($r; "credit: refused once a payment exists"; Not(cs.Billing.me.credit($kestrel; "x"; $now; $me).success); "")
$x:=cs.Billing.me.pay($kestrel; $kestrel.balance; "Card"; $now; $me)
$kestrel.reload()
TEST_Check($r; "payment: the balance closes the invoice"; ($kestrel.status="Paid") && ($kestrel.balance=0); $kestrel.status)
TEST_Check($r; "payment: a paid invoice takes no more"; Not(cs.Billing.me.pay($kestrel; 1; "Card"; $now; $me).success); "")
// ---- credit and correct
$i:=ds.Invoice.query("status = :1 and periodFromMin = :2"; "Issued"; $from).orderBy("number").first()
var $sessions : Integer:=$i.sessions.length
$x:=cs.Billing.me.credit($i; "Wrong cost centre"; $now; $me)
var $note : cs.InvoiceEntity:=ds.Invoice.get($x.creditID)
$i.reload()
TEST_Check($r; "credit: exact reversal, original marked"; ($i.status="Credited") && (Round($i.totalAmount+$note.totalAmount; 2)=0) && ($note.creditsNumber=$i.number) && (Round($note.lines.sum("amount"); 2)=$note.netAmount); String($x.message))
$x:=cs.Billing.me.run($from; $to; $now; $me)
var $again : cs.InvoiceEntity:=ds.Invoice.query("customerID = :1 and periodFromMin = :2 and status = :3"; $i.customerID; $from; "Issued").first()
TEST_Check($r; "credit: the same sessions can be invoiced again"; ($again.sessions.length=$sessions) && ($again.totalAmount=$i.totalAmount); String($x.message))
// A stale copy of a record must not overwrite a newer one.
var $stale : cs.InvoiceEntity:=ds.Invoice.get($again.ID)
var $fresh : cs.InvoiceEntity:=ds.Invoice.query("ID = :1"; $again.ID).first().clone()
$fresh.reason:="first writer"
$x:=$fresh.save()
$stale.reason:="second writer"
$x:=$stale.save()
TEST_Check($r; "conflict: a stale invoice copy is refused"; Not($x.success) && ($x.status=dk status stamp has changed); JSON Stringify($x))
// ---- energy
var $rows : Collection:=cs.Energy.me.reconciliation($from; $to)
TEST_Check($r; "energy: the two inflated bills are flagged, no other"; ($rows.query("flag = :1"; True).length=2) && ($rows.query("flag = :1 and loss > 0.16"; True).length=2); String($rows.query("flag = :1"; True).length))
var $p : cs.EnergyPurchaseEntity:=ds.EnergyPurchase.get($rows.query("flag = :1"; True).first().id)
TEST_Check($r; "energy: approval outside tolerance needs a reason"; Not(cs.Energy.me.decide($p; "Approved"; ""; $now; $me).success); "")
TEST_Check($r; "energy: a dispute needs a reason"; Not(cs.Energy.me.decide($p; "Disputed"; ""; $now; $me).success); "")
TEST_Check($r; "energy: disputed with a reason"; cs.Energy.me.decide($p; "Disputed"; "Import meter"; $now; $me).success; "")
var $ok : cs.EnergyPurchaseEntity:=ds.EnergyPurchase.get($rows.query("flag = :1"; False).first().id)
TEST_Check($r; "energy: approval within tolerance"; cs.Energy.me.decide($ok; "Approved"; ""; $now; $me).success; "")
TEST_Check($r; "energy: an approved bill is final"; Not(cs.Energy.me.decide($ok; "Disputed"; "late"; $now; $me).success); "")
return {number: $again.number; total: $again.totalAmount; purchase: $p.reference; invoices: ds.Invoice.all().length; sessions: ds.ChargingSession.all().length; audits: ds.AuditEvent.all().length}
