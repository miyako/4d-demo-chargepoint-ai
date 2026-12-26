Class extends Entity

Function get balance() : Real
	return (This.status="Issued") ? Round(This.totalAmount-This.paid(); 2) : 0

// Queried afresh: a relation already read in this process would miss a payment just saved.
Function paid() : Real
	return Num(ds.Payment.query("invoiceID = :1"; This.ID).sum("amount"))
