// Second launch on the same data file: what TEST_Run committed must still be there.
var $report : Object:={results: []; failed: 0}
var $mark : Object:=JSON Parse(File("/PACKAGE/Evidence/reopen-mark.json").getText())
var $i : cs.InvoiceEntity:=ds.Invoice.query("number = :1"; $mark.number).first()
TEST_Check($report; "reopen: corrected invoice and total persisted"; ($i#Null) && ($i.totalAmount=$mark.total); JSON Stringify($mark))
TEST_Check($report; "reopen: disputed supplier bill persisted"; ds.EnergyPurchase.query("reference = :1"; $mark.purchase).first().status="Disputed"; $mark.purchase)
TEST_Check($report; "reopen: record counts unchanged"; (ds.Invoice.all().length=$mark.invoices) && (ds.ChargingSession.all().length=$mark.sessions) && (ds.AuditEvent.all().length=$mark.audits); "")
TEST_Check($report; "reopen: seeding again changes nothing"; cs.Seeder.new(0).run().skipped=True; "")
$report.total:=$report.results.length
$report.passed:=$report.total-$report.failed
File("/PACKAGE/Evidence/reopen-results.json").setText(JSON Stringify($report; *))
LOG EVENT(Into system standard outputs; "ChargePoint reopen: "+String($report.passed)+"/"+String($report.total)+" passed\n")
QUIT 4D(($report.failed=0) ? 0 : 1)
