// Month-end: look at what is held, issue the run, follow the money.
property invoiceID : Integer
property ddMonth; ddStatus; previewItem; heldItem; invoiceItem; line : Object
property monthList; preview; held; invoices; lines : Collection
property summary; heldTitle; title; meta; total : Text

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.invoiceID:=0

Function start()
	This.monthList:=This.months()
	This.ddMonth:=This.drop(This.monthList.extract("label"); "")
	This.ddStatus:=This.drop(["All documents"; "Issued"; "Overdue"; "Paid"; "Credited"; "Credit notes"]; "All documents")

Function month() : Object
	return This.monthList[This.ddMonth.index]

Function load()
	var $m : Object:=This.month()
	var $p : Object:=cs.Billing.me.preview($m.from; $m.to)
	var $c : Object
	For each ($c; $p.customers)
		$c.feeText:=cs.Money.me.text($c.fee)
		$c.netText:=cs.Money.me.text($c.net)
	End for each
	This.preview:=$p.customers
	This.summary:=($p.customers.length=0) ? ("Nothing waits to be invoiced for "+$m.label+".") : (String($p.customers.length)+" customers, "+cs.Money.me.text($p.net)+" net of VAT. Held sessions are left out until released.")
	OBJECT SET ENABLED(*; "btn_run"; $p.customers.length>0)
	This.held:=cs.Billing.me.exceptions($m.from; $m.to)
	For each ($c; This.held)
		$c.amountText:=cs.Money.me.text($c.amount)
	End for each
	This.heldTitle:=String(This.held.length)+" session(s) held for a decision"
	This.loadInvoices()

Function loadInvoices()
	var $f : Text:=This.choice(This.ddStatus)
	var $sel : cs.InvoiceSelection
	Case of
		: ($f="All documents")
			$sel:=ds.Invoice.all()
		: ($f="Credit notes")
			$sel:=ds.Invoice.query("kind = :1"; "Credit")
		: ($f="Overdue")
			$sel:=ds.Invoice.query("status = :1 and dueMin < :2"; "Issued"; This.now())
		Else
			$sel:=ds.Invoice.query("status = :1"; $f)
	End case
	var $rows : Collection:=[]
	var $i : cs.InvoiceEntity
	For each ($i; $sel.orderBy("issuedMin desc, number desc"))
		$rows.push({id: $i.ID; number: $i.number; customer: $i.customer.name; period: cs.Clock.me.monthLabel($i.periodFromMin); total: cs.Money.me.text($i.totalAmount); status: (($i.status="Issued") && ($i.dueMin<This.now())) ? "Overdue" : $i.status; due: ($i.kind="Credit") ? "" : cs.Clock.me.longDay($i.dueMin)})
	End for each
	This.invoices:=$rows
	If ($rows.extract("id").indexOf(This.invoiceID)<0)
		This.invoiceID:=($rows.length>0) ? $rows[0].id : 0
	End if
	This.select("lb_inv"; $rows; "id"; This.invoiceID)
	This.loadInvoice()

Function invoice() : cs.InvoiceEntity
	return (This.invoiceID>0) ? ds.Invoice.get(This.invoiceID) : Null

Function loadInvoice()
	var $i : cs.InvoiceEntity:=This.invoice()
	var $n : Text
	If ($i=Null)
		This.title:="No document"
		This.meta:=""
		This.total:=""
		This.lines:=[]
		For each ($n; ["btn_invprev"; "btn_invpdf"; "btn_pay"; "btn_credit"])
			OBJECT SET ENABLED(*; $n; False)
		End for each
		return
	End if
	$i.reload()
	This.title:=$i.number+" · "+$i.customer.name+" · "+$i.status
	This.meta:="Period "+cs.Clock.me.monthLabel($i.periodFromMin)+" · issued "+cs.Clock.me.longDay($i.issuedMin)+(($i.kind="Credit") ? (" · credits "+$i.creditsNumber) : (" · due "+cs.Clock.me.longDay($i.dueMin)))+" · "+String($i.sessions.length)+" sessions"+(($i.reason="") ? "" : ("\nReason: "+$i.reason))
	var $rows : Collection:=[]
	var $l : cs.InvoiceLineEntity
	For each ($l; $i.lines.orderBy("position"))
		$rows.push({label: $l.label; quantity: String($l.quantity; "###,##0.###")+" "+$l.unit; price: ($l.unitPrice=0) ? "" : String($l.unitPrice; "###,##0.00##;-###,##0.00##"); amount: cs.Money.me.text($l.amount)})
	End for each
	This.lines:=$rows
	This.total:="Net "+cs.Money.me.text($i.netAmount)+"    VAT "+cs.Money.me.text($i.taxAmount)+"    Total "+cs.Money.me.text($i.totalAmount)+(($i.status="Issued") ? ("    To pay "+cs.Money.me.text($i.balance)) : "")
	OBJECT SET ENABLED(*; "btn_invprev"; True)
	OBJECT SET ENABLED(*; "btn_invpdf"; True)
	OBJECT SET ENABLED(*; "btn_pay"; $i.status="Issued")
	OBJECT SET ENABLED(*; "btn_credit"; ($i.status="Issued") && ($i.paid()=0))

Function runMonth() : Boolean
	var $m : Object:=This.month()
	var $r : Object:=cs.Billing.me.run($m.from; $m.to; This.now(); This.actor())
	If ($r.success)
		This.invoiceID:=0
	End if
	This.load()
	return This.report($r; String($r.message))

// Every held session of the same customer with the same reason.
Function alike($item : Object) : Collection
	return This.held.query("customer = :1 and why = :2"; $item.customer; $item.why).extract("id")

Function releaseAll($ids : Collection; $reason : Text) : Boolean
	var $r : Object:=cs.Billing.me.releaseAll($ids; $reason; This.now(); This.actor())
	This.load()
	return This.report($r; String($ids.length)+" session(s) released to billing.")

Function clicked($name : Text)
	var $i : cs.InvoiceEntity:=This.invoice()
	var $reason : Text
	Case of
		: ($name="btn_run")
			CONFIRM("Issue "+String(This.preview.length)+" invoice(s) for "+This.month().label+"? Issued invoices can only be corrected with a credit note."; "Issue invoices"; "Not yet")
			If (OK=1)
				This.runMonth()
			End if
		: ($name="btn_release") || ($name="btn_releaseall")
			If (This.heldItem=Null)
				This.message:="Select a held session first."
			Else
				var $ids : Collection:=($name="btn_release") ? [This.heldItem.id] : This.alike(This.heldItem)
				$reason:=Request("Why can "+String($ids.length)+" session(s) be billed?"; ""; "Release"; "Cancel")
				If (OK=1)
					This.releaseAll($ids; $reason)
				End if
			End if
		: ($name="btn_invprev")
			cs.Documents.me.preview(cs.Documents.me.invoice($i))
		: ($name="btn_invpdf")
			This.savePDF(cs.Documents.me.invoice($i); $i.number+".pdf")
		: ($name="btn_pay")
			var $ask : cs.Ask:=cs.Ask.new("Payment for "+$i.number; "Outstanding: "+cs.Money.me.text($i.balance)+". A part payment leaves the invoice open."; [{label: "Amount, £"; text: String($i.balance)}; {label: "Method"; values: ["Bank transfer"; "Card"; "Direct debit"]}])
			If ($ask.show())
				var $paid : Object:=cs.Billing.me.pay($i; Num($ask.answer(0)); $ask.answer(1); This.now(); This.actor())
				This.loadInvoices()
				This.report($paid; "Payment recorded.")
			End if
		: ($name="btn_credit")
			$reason:=Request("Reason, printed on the credit note:"; ""; "Issue credit note"; "Cancel")
			If (OK=1)
				var $credit : Object:=cs.Billing.me.credit($i; $reason; This.now(); This.actor())
				This.load()
				This.report($credit; "Credit note "+String($credit.number)+" issued. The sessions can be invoiced again.")
			End if
	End case

Function changed($name : Text)
	This.message:=""
	If ($name="dd_month")
		This.load()
	Else
		This.loadInvoices()
	End if

Function selected($name : Text)
	If ($name="lb_inv") && (This.invoiceItem#Null)
		This.invoiceID:=This.invoiceItem.id
		This.message:=""
		This.loadInvoice()
	End if
