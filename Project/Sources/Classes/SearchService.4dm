// Search over persisted records. Every value is passed to ORDA as a query placeholder.
singleton Class constructor()

Function kinds() : Collection
	return ["Everything"; "Sessions"; "Stations"; "Work orders"; "Customers"; "Invoices"; "Energy bills"]

// criteria: {text; kind; status; stationID; fromMin; toMin; minAmount; maxAmount; weekday; hour}
Function run($c : Object) : Object
	var $out : Collection:=[]
	var $text : Text:="@"+Replace string(String($c.text); "@"; "")+"@"
	var $all : Boolean:=(String($c.kind)="Everything") || (String($c.kind)="")
	var $limit : Integer:=2000
	// "@" on the right of = is a wildcard, so emptiness is decided from the criteria, not from the patterns.
	var $hasText : Boolean:=(Length(Replace string(String($c.text); "@"; ""))>0)
	var $anyStatus : Boolean:=(String($c.status)="")
	var $from : Integer:=Num($c.fromMin)
	var $to : Integer:=(Num($c.toMin)>0) ? Num($c.toMin) : 2000000000
	var $min : Real:=Num($c.minAmount)
	var $max : Real:=(Num($c.maxAmount)>0) ? Num($c.maxAmount) : 1000000000
	var $status : Text:=(String($c.status)="") ? "@" : $c.status
	var $amounts : Boolean:=($min>0) || (Num($c.maxAmount)>0)
	var $total : Integer:=0
	var $dated : Boolean:=($from>0) || (Num($c.toMin)>0)
	If ($all && $hasText) || ($c.kind="Sessions")
		var $s : cs.ChargingSessionSelection:=ds.ChargingSession.query("startMin >= :1 and startMin < :2 and netAmount >= :3 and netAmount <= :4 and status = :5"; $from; $to; $min; $max; $status)
		If (Num($c.stationID)>0)
			$s:=$s.query("connector.charger.stationID = :1"; $c.stationID)
		End if
		If ($hasText)
			$s:=$s.query("number = :1 or customer.name = :1 or connector.code = :1 or connector.charger.station.name = :1"; $text)
		End if
		If ($c.weekday#Null)
			$s:=This._atHour($s; $c.weekday; $c.hour)
		End if
		$total+=$s.length
		var $e : cs.ChargingSessionEntity
		For each ($e; $s.orderBy("startMin desc").slice(0; $limit))
			$out.push({kind: "Session"; title: $e.number+" · "+$e.customer.name; detail: $e.connector.charger.station.name+" · "+$e.connector.plug+" "+String($e.connector.powerKW)+" kW · "+String(Round($e.energyKWh; 1))+" kWh"; status: $e.status; when: cs.Clock.me.label($e.startMin); amount: cs.Money.me.text($e.netAmount); sort: $e.startMin; page: 1; id: $e.connector.charger.stationID})
		End for each
	End if
	If (($all && Not($dated)) || ($c.kind="Stations")) && Not($amounts)
		var $st : cs.StationEntity
		For each ($st; ds.Station.query("name = :1 or code = :1 or town = :1 or siteType = :1"; $text).orderBy("name"))
			If ($anyStatus || ($st.health=$status)) && ((Num($c.stationID)=0) || ($st.ID=$c.stationID))
				$total+=1
				$out.push({kind: "Station"; title: $st.name; detail: $st.siteType+" in "+$st.town+" · "+String($st.connectors().length)+" connectors · "+$st.plan.name; status: $st.health; when: ""; amount: ""; sort: 2000000000; page: 1; id: $st.ID})
			End if
		End for each
	End if
	If ($all || ($c.kind="Work orders")) && Not($amounts)
		var $ws : cs.WorkOrderSelection:=ds.WorkOrder.query("(number = :1 or title = :1 or station.name = :1 or technician.name = :1 or fault.code = :1) and status = :2 and raisedMin >= :3 and raisedMin < :4"; $text; $status; $from; $to)
		If (Num($c.stationID)>0)
			$ws:=$ws.query("stationID = :1"; $c.stationID)
		End if
		$total+=$ws.length
		var $w : cs.WorkOrderEntity
		For each ($w; $ws)
			$out.push({kind: "Work order"; title: $w.number+" · "+$w.title; detail: $w.station.name+(($w.technician=Null) ? " · unassigned" : (" · "+$w.technician.name)); status: $w.status; when: cs.Clock.me.label($w.raisedMin); amount: ""; sort: $w.raisedMin; page: 4; id: $w.ID})
		End for each
	End if
	If (($all && Not($dated)) || ($c.kind="Customers")) && Not($amounts) && (Num($c.stationID)=0)
		var $cu : cs.CustomerEntity
		For each ($cu; ds.Customer.query("name = :1 or code = :1 or kind = :1 or contracts.number = :1"; $text).orderBy("name"))
			var $k : cs.ContractEntity:=$cu.contracts.orderBy("endMin desc").first()
			var $state : Text:=($k=Null) ? "No contract" : (($k.endMin>cs.Clock.me.now()) ? "Active" : "Expired")
			If $anyStatus || ($state=$status)
				$total+=1
				$out.push({kind: "Customer"; title: $cu.name; detail: $cu.kind+(($k=Null) ? "" : (" · "+$k.number+" · "+String($k.discountPct)+" % discount")); status: $state; when: ($k=Null) ? "" : ("to "+cs.Clock.me.longDay($k.endMin)); amount: ""; sort: 1; page: 5; id: 0; customerID: $cu.ID})
			End if
		End for each
	End if
	If ($all || ($c.kind="Invoices")) && (Num($c.stationID)=0)
		var $is : cs.InvoiceSelection:=ds.Invoice.query("(number = :1 or customer.name = :1 or creditsNumber = :1) and status = :2 and issuedMin >= :3 and issuedMin < :4"; $text; $status; $from; $to)
		If ($amounts)
			$is:=$is.query("totalAmount >= :1 and totalAmount <= :2"; $min; $max)
		End if
		$total+=$is.length
		var $i : cs.InvoiceEntity
		For each ($i; $is)
			$out.push({kind: ($i.kind="Credit") ? "Credit note" : "Invoice"; title: $i.number+" · "+$i.customer.name; detail: cs.Clock.me.monthLabel($i.periodFromMin); status: $i.status; when: cs.Clock.me.label($i.issuedMin); amount: cs.Money.me.text($i.totalAmount); sort: $i.issuedMin; page: 5; id: $i.ID})
		End for each
	End if
	If ($all || ($c.kind="Energy bills"))
		var $ps : cs.EnergyPurchaseSelection:=ds.EnergyPurchase.query("(reference = :1 or station.name = :1 or supplier.name = :1) and status = :2 and periodFromMin >= :3 and periodFromMin < :4 and amount >= :5 and amount <= :6"; $text; $status; $from; $to; $min; $max)
		If (Num($c.stationID)>0)
			$ps:=$ps.query("stationID = :1"; $c.stationID)
		End if
		$total+=$ps.length
		var $p : cs.EnergyPurchaseEntity
		For each ($p; $ps)
			$out.push({kind: "Energy bill"; title: $p.reference+" · "+$p.station.name; detail: $p.supplier.name+" · "+String(Round($p.billedKWh; 0); "###,##0")+" kWh"; status: $p.status; when: cs.Clock.me.monthLabel($p.periodFromMin); amount: cs.Money.me.text($p.amount); sort: $p.periodFromMin; page: 6; id: $p.ID})
		End for each
	End if
	return {rows: $out.orderBy("sort desc"); total: $total; shown: $out.length}

// Sessions occupying a connector during one weekday-and-hour cell of the heat map.
Function _atHour($s : cs.ChargingSessionSelection; $weekday : Integer; $hour : Integer) : cs.ChargingSessionSelection
	var $ids : Collection:=[]
	var $o : Object
	For each ($o; $s.toCollection("ID,startMin,endMin"))
		var $t : Integer:=($o.startMin\60)*60
		While ($t<$o.endMin)
			If (cs.Clock.me.weekday($t)=$weekday) && (cs.Clock.me.hour($t)=$hour)
				$ids.push($o.ID)
				$t:=$o.endMin
			End if
			$t+=60
		End while
	End for each
	return ds.ChargingSession.query("ID in :1"; $ids)

Function csv($rows : Collection) : Text
	var $lines : Collection:=["Kind,Record,Context,Status,When,Amount"]
	var $row : Object
	For each ($row; $rows)
		var $cells : Collection:=[]
		var $value : Text
		For each ($value; [$row.kind; $row.title; $row.detail; $row.status; $row.when; $row.amount])
			If ($value#"") && (Position(Substring($value; 1; 1); "=+-@")>0)
				$value:="'"+$value  // keep spreadsheets from reading free text as a formula
			End if
			$cells.push("\""+Replace string($value; "\""; "\"\"")+"\"")
		End for each
		$lines.push($cells.join(","))
	End for each
	return $lines.join("\r\n")+"\r\n"
