// Monthly account billing. A session is billed once: InvoiceSession links it to a live invoice and its status
// becomes Billed in the same transaction. Issued documents are never edited; a credit note reverses them.
property taxRate : Real

singleton Class constructor()
	This.taxRate:=20

Function contractAt($customer : cs.CustomerEntity; $min : Integer) : cs.ContractEntity
	return ds.Contract.query("customerID = :1 and startMin <= :2 and endMin > :2 and status = :3"; $customer.ID; $min; "Active").first()

// Reasons to keep a session out of billing until someone has looked at it.
Function sessionProblems($s : cs.ChargingSessionEntity) : Collection
	var $out : Collection:=[]
	If ($s.reviewNote#"")
		return $out  // released by a named person, with the reason on record
	End if
	If (Abs(($s.meterEnd-$s.meterStart)-$s.energyKWh)>0.05)
		$out.push("Meters show "+String(Round($s.meterEnd-$s.meterStart; 1))+" kWh, session "+String(Round($s.energyKWh; 1))+" kWh")
	End if
	var $limit : Real:=($s.connector.powerKW*($s.chargeEndMin-$s.startMin))/60
	If ($s.energyKWh>($limit*1.02))
		$out.push("Too much energy for "+String($s.connector.powerKW)+" kW in "+String($s.chargeEndMin-$s.startMin)+" min")
	End if
	If ($s.contract=Null)
		$out.push("No contract on record")
	Else
		If ($s.startMin>=$s.contract.endMin) || ($s.startMin<$s.contract.startMin)
			$out.push("Contract "+$s.contract.number+" was not in force")
		End if
	End if
	return $out

Function _unbilled($from : Integer; $to : Integer) : cs.ChargingSessionSelection
	return ds.ChargingSession.query("status = :1 and startMin >= :2 and startMin < :3"; "Completed"; $from; $to)

Function exceptions($from : Integer; $to : Integer) : Collection
	var $out : Collection:=[]
	var $s : cs.ChargingSessionEntity
	For each ($s; This._unbilled($from; $to).orderBy("startMin"))
		var $why : Collection:=This.sessionProblems($s)
		If ($why.length>0)
			$out.push({id: $s.ID; number: $s.number; customer: $s.customer.name; station: $s.connector.charger.station.name; when: cs.Clock.me.label($s.startMin); amount: $s.netAmount; why: $why.join("; ")})
		End if
	End for each
	return $out

// Several sessions share one decision, for example every session under a lapsed contract: all or none.
Function releaseAll($ids : Collection; $reason : Text; $atMin : Integer; $actor : Text) : Object
	If ($ids.length=0) || ($reason="")
		return {success: False; message: "Choose sessions and give the reason for releasing them."}
	End if
	return cs.Db.me.atomic(Formula(cs.Billing.me._releaseAll($ids; $reason; $atMin; $actor)))

Function _releaseAll($ids : Collection; $reason : Text; $atMin : Integer; $actor : Text) : Object
	var $s : cs.ChargingSessionEntity
	For each ($s; ds.ChargingSession.query("ID in :1"; $ids))
		If ($s.status#"Completed")
			throw(1402; $s.number+" is "+Lowercase($s.status)+"; nothing was released.")
		End if
		This._release($s; $reason; $atMin; $actor)
	End for each
	return {count: $ids.length}

Function release($s : cs.ChargingSessionEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	$s.reload()
	If ($reason="")
		return {success: False; message: "Give the reason for releasing this session to billing."}
	End if
	If ($s.status#"Completed")
		return {success: False; message: $s.number+" is "+Lowercase($s.status)+"."}
	End if
	return cs.Db.me.atomic(Formula(cs.Billing.me._release($s; $reason; $atMin; $actor)))

Function _release($s : cs.ChargingSessionEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	$s.reviewNote:=$reason
	cs.Db.me.save($s)
	cs.Audit.me.log("Session"; $s.ID; "Released"; $s.number+": "+$reason; $atMin; $actor)
	return {}

// What a run would invoice, without writing anything.
Function preview($from : Integer; $to : Integer) : Object
	var $held : Collection:=This.exceptions($from; $to).extract("id")
	var $by : Object:={}
	var $customers : Collection:=[]
	var $s : Object
	For each ($s; This._unbilled($from; $to).toCollection("ID,customerID,contractID,netAmount"))
		If ($held.indexOf($s.ID)<0)
			var $key : Text:=String($s.customerID)
			If ($by[$key]=Null)
				$by[$key]:={customerID: $s.customerID; contractID: $s.contractID; ids: []; amount: 0}
				$customers.push($by[$key])
			End if
			$by[$key].ids.push($s.ID)
			$by[$key].amount+=$s.netAmount
		End if
	End for each
	var $c : Object
	var $net : Real:=0
	For each ($c; $customers)
		$c.name:=ds.Customer.get($c.customerID).name
		$c.sessions:=$c.ids.length
		// The monthly fee is due once per period even when a correction is billed later.
		$c.fee:=This._feeBilled($c.customerID; $from) ? 0 : ds.Contract.get($c.contractID).monthlyFee
		$c.net:=Round($c.amount+$c.fee; 2)
		$net+=$c.net
	End for each
	return {customers: $customers.orderBy("name asc"); held: $held.length; net: Round($net; 2)}

Function _feeBilled($customerID : Integer; $from : Integer) : Boolean
	return ds.InvoiceLine.query("invoice.customerID = :1 and invoice.periodFromMin = :2 and invoice.kind = :3 and invoice.status # :4 and unit = :5"; $customerID; $from; "Invoice"; "Credited"; "month").length>0

// Issues one invoice per customer. Running the period again bills only what is new, so repeating is harmless.
Function run($from : Integer; $to : Integer; $atMin : Integer; $actor : Text) : Object
	If ($to>$atMin)
		return {success: False; message: cs.Clock.me.monthLabel($from)+" has not ended yet."}
	End if
	var $plan : Object:=This.preview($from; $to)
	If ($plan.customers.length=0)
		return {success: True; invoices: 0; message: "Nothing left to bill for "+cs.Clock.me.monthLabel($from)+"."}
	End if
	return cs.Db.me.atomic(Formula(cs.Billing.me._run($plan; $from; $to; $atMin; $actor)))

Function _run($plan : Object; $from : Integer; $to : Integer; $atMin : Integer; $actor : Text) : Object
	var $run : cs.BillingRunEntity:=ds.BillingRun.new()
	$run.number:="BR-"+String(cs.Db.me.nextNumber("run"); "0000")
	$run.periodFromMin:=$from
	$run.periodToMin:=$to
	$run.createdMin:=$atMin
	$run.actor:=$actor
	cs.Db.me.save($run)
	var $c : Object
	For each ($c; $plan.customers)
		This._invoice($run; $c; $atMin; $actor)
	End for each
	return {runID: $run.ID; invoices: $plan.customers.length; net: $plan.net; message: $run.number+": "+String($plan.customers.length)+" invoice(s), "+cs.Money.me.text($plan.net)+" net."}

Function _number($atMin : Integer; $prefix : Text) : Text
	return $prefix+"-"+String(Year of(cs.Clock.me.day($atMin)))+"-"+String(cs.Db.me.nextNumber("invoice"); "00000")

Function _invoice($run : cs.BillingRunEntity; $c : Object; $atMin : Integer; $actor : Text) : cs.InvoiceEntity
	var $customer : cs.CustomerEntity:=ds.Customer.get($c.customerID)
	var $contract : cs.ContractEntity:=ds.Contract.get($c.contractID)
	var $i : cs.InvoiceEntity:=ds.Invoice.new()
	$i.number:=This._number($atMin; "INV")
	$i.run:=$run
	$i.customer:=$customer
	$i.contract:=$contract
	$i.kind:="Invoice"
	$i.status:="Issued"
	$i.issuedMin:=$atMin
	$i.dueMin:=$atMin+($contract.paymentDays*1440)
	$i.billedTo:=$customer.name+"\n"+$customer.address
	$i.periodFromMin:=$run.periodFromMin
	$i.periodToMin:=$run.periodToMin
	$i.taxRate:=This.taxRate
	cs.Db.me.save($i)
	// One line per tariff band, then discount, idle time, session fees and the contract fee.
	var $sessions : cs.ChargingSessionSelection:=ds.ChargingSession.query("ID in :1"; $c.ids).orderBy("startMin")
	var $lines : Collection:=[]
	var $bands : Object:={}
	var $b : Object
	For each ($b; $sessions.bands.toCollection("label,kWh,price,amount,session.tariffVersion.plan.name"))
		var $plan : Text:=$b.session.tariffVersion.plan.name
		var $key : Text:=$plan+"|"+$b.label+"|"+String($b.price)
		If ($bands[$key]=Null)
			$bands[$key]:={label: $plan+", "+Lowercase($b.label)+" rate"; quantity: 0; unit: "kWh"; unitPrice: $b.price; amount: 0}
			$lines.push($bands[$key])
		End if
		$bands[$key].quantity+=$b.kWh
		$bands[$key].amount+=$b.amount
	End for each
	$lines:=$lines.orderBy("label asc")
	var $discount : Real:=Round($sessions.sum("discountAmount"); 2)
	If ($discount>0)
		$lines.push({label: "Contract discount on energy ("+String($contract.discountPct)+" %)"; quantity: 1; unit: "period"; unitPrice: -$discount; amount: -$discount})
	End if
	var $idle : Real:=Round($sessions.sum("idleAmount"); 2)
	If ($idle>0)
		$lines.push({label: "Idle time after charging"; quantity: $sessions.query("idleAmount > 0").length; unit: "session"; unitPrice: 0; amount: $idle})
	End if
	var $fee : Real:=Round($sessions.sum("sessionFee"); 2)
	If ($fee>0)
		$lines.push({label: "Connection fees"; quantity: $sessions.length; unit: "session"; unitPrice: 0; amount: $fee})
	End if
	If ($c.fee>0)
		$lines.push({label: "Service contract "+$contract.number; quantity: 1; unit: "month"; unitPrice: $c.fee; amount: $c.fee})
	End if
	var $net : Real:=0
	var $position : Integer:=0
	var $source : Object
	For each ($source; $lines)
		$position+=1
		var $line : cs.InvoiceLineEntity:=ds.InvoiceLine.new()
		$line.invoice:=$i
		$line.position:=$position
		$line.label:=$source.label
		$line.quantity:=Round($source.quantity; 3)
		$line.unit:=$source.unit
		$line.unitPrice:=$source.unitPrice
		$line.amount:=Round($source.amount; 2)
		cs.Db.me.save($line)
		$net+=$line.amount
	End for each
	var $s : cs.ChargingSessionEntity
	For each ($s; $sessions)
		If ($s.status#"Completed")
			throw(1401; $s.number+" was billed by another run.")
		End if
		var $link : cs.InvoiceSessionEntity:=ds.InvoiceSession.new()
		$link.invoice:=$i
		$link.session:=$s
		$link.amount:=$s.netAmount
		cs.Db.me.save($link)
		$s.status:="Billed"
		cs.Db.me.save($s)
	End for each
	$i.netAmount:=Round($net; 2)
	$i.taxAmount:=Round(($i.netAmount*$i.taxRate)/100; 2)
	$i.totalAmount:=Round($i.netAmount+$i.taxAmount; 2)
	cs.Db.me.save($i)
	cs.Audit.me.log("Invoice"; $i.ID; "Issued"; $i.number+", "+cs.Money.me.text($i.totalAmount); $atMin; $actor)
	return $i

Function pay($i : cs.InvoiceEntity; $amount : Real; $method : Text; $atMin : Integer; $actor : Text) : Object
	$i.reload()
	If ($i.kind#"Invoice") || ($i.status#"Issued")
		return {success: False; message: $i.number+" is "+Lowercase($i.status)+"; no payment is expected."}
	End if
	If ($amount<=0) || (Round($amount; 2)>$i.balance)
		return {success: False; message: "Enter an amount up to the balance of "+cs.Money.me.text($i.balance)+"."}
	End if
	return cs.Db.me.atomic(Formula(cs.Billing.me._pay($i; Round($amount; 2); $method; $atMin; $actor)))

Function _pay($i : cs.InvoiceEntity; $amount : Real; $method : Text; $atMin : Integer; $actor : Text) : Object
	var $p : cs.PaymentEntity:=ds.Payment.new()
	$p.invoice:=$i
	$p.amount:=$amount
	$p.method:=$method
	$p.paidMin:=$atMin
	cs.Db.me.save($p)
	If (Round($i.paid(); 2)>=$i.totalAmount)
		$i.status:="Paid"
	End if
	cs.Db.me.save($i)  // always saved, so a concurrent payment is detected by its stamp
	cs.Audit.me.log("Invoice"; $i.ID; "Payment"; cs.Money.me.text($amount)+" by "+Lowercase($method); $atMin; $actor)
	return {status: $i.status}

// Reverses an unpaid invoice in full. Its sessions return to the unbilled pool for a corrected invoice.
Function credit($i : cs.InvoiceEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	$i.reload()
	If ($i.kind#"Invoice") || ($i.status#"Issued") || ($i.paid()>0)
		return {success: False; message: "Only an issued invoice without payments can be credited."}
	End if
	If ($reason="")
		return {success: False; message: "Give the reason; it is printed on the credit note."}
	End if
	return cs.Db.me.atomic(Formula(cs.Billing.me._credit($i; $reason; $atMin; $actor)))

Function _credit($i : cs.InvoiceEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	var $n : cs.InvoiceEntity:=ds.Invoice.new()
	$n.number:=This._number($atMin; "CN")
	$n.runID:=$i.runID
	$n.customerID:=$i.customerID
	$n.contractID:=$i.contractID
	$n.kind:="Credit"
	$n.status:="Final"
	$n.issuedMin:=$atMin
	$n.dueMin:=$atMin
	$n.billedTo:=$i.billedTo
	$n.periodFromMin:=$i.periodFromMin
	$n.periodToMin:=$i.periodToMin
	$n.netAmount:=-$i.netAmount
	$n.taxRate:=$i.taxRate
	$n.taxAmount:=-$i.taxAmount
	$n.totalAmount:=-$i.totalAmount
	$n.creditsNumber:=$i.number
	$n.reason:=$reason
	cs.Db.me.save($n)
	var $line : cs.InvoiceLineEntity
	For each ($line; $i.lines.orderBy("position"))
		var $back : cs.InvoiceLineEntity:=ds.InvoiceLine.new()
		$back.invoice:=$n
		$back.position:=$line.position
		$back.label:=$line.label
		$back.quantity:=$line.quantity
		$back.unit:=$line.unit
		$back.unitPrice:=-$line.unitPrice
		$back.amount:=-$line.amount
		cs.Db.me.save($back)
	End for each
	var $s : cs.ChargingSessionEntity
	For each ($s; $i.sessions.session)
		$s.status:="Completed"
		cs.Db.me.save($s)
	End for each
	$i.status:="Credited"
	$i.reason:=$reason
	cs.Db.me.save($i)
	cs.Audit.me.log("Invoice"; $i.ID; "Credited"; $n.number+": "+$reason; $atMin; $actor)
	return {creditID: $n.ID; number: $n.number}
