// Connector availability and the questions asked about the network as a whole.
singleton Class constructor()

// The single place where a connector changes state; each change leaves an event.
Function setStatus($c : cs.ConnectorEntity; $status : Text; $reason : Text; $atMin : Integer; $actor : Text)
	$c.status:=$status
	$c.statusSinceMin:=$atMin
	$c.revision:=$c.revision+1
	cs.Db.me.save($c)
	var $e : cs.ConnectorEventEntity:=ds.ConnectorEvent.new()
	$e.connector:=$c
	$e.atMin:=$atMin
	$e.status:=$status
	$e.reason:=$reason
	$e.actor:=$actor
	cs.Db.me.save($e)

// Planned withdrawal and return, without a fault.
Function withdraw($c : cs.ConnectorEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	$c.reload()
	If ($reason="")
		return {success: False; message: "Give a reason for taking a connector offline."}
	End if
	If ($c.status#"Available")
		return {success: False; message: $c.code+" is "+Lowercase($c.status)+"; only an available connector can be taken offline."}
	End if
	return cs.Db.me.atomic(Formula(cs.Network.me.setStatus($c; "Offline"; $reason; $atMin; $actor)))

Function restore($c : cs.ConnectorEntity; $atMin : Integer; $actor : Text) : Object
	$c.reload()
	If ($c.status#"Offline")
		return {success: False; message: "Only an offline connector can be returned here. Faults are cleared by completing their work order."}
	End if
	return cs.Db.me.atomic(Formula(cs.Network.me.setStatus($c; "Available"; "Returned to service"; $atMin; $actor)))

// Share of the window a connector was usable, from its recorded events.
Function availability($connectorIDs : Collection; $from : Integer; $to : Integer) : Real
	If ($connectorIDs.length=0) || ($to<=$from)
		return 0
	End if
	var $down : Integer:=0
	var $events : Collection:=ds.ConnectorEvent.query("connectorID in :1 and atMin < :2 and (status = :3 or status = :4 or reason = :5)"; $connectorIDs; $to; "Faulted"; "Offline"; "Return@").orderBy("connectorID asc, atMin asc, ID asc").toCollection("connectorID,atMin,status")
	var $openID; $since : Integer
	var $e : Object
	For each ($e; $events)
		If ($openID>0) && ($openID#$e.connectorID)
			$down+=$to-(($since>$from) ? $since : $from)
			$openID:=0
		End if
		If ($e.status="Available")
			If ($openID>0) && ($e.atMin>$from)
				$down+=$e.atMin-(($since>$from) ? $since : $from)
			End if
			$openID:=0
		Else
			If ($openID=0)
				$openID:=$e.connectorID
				$since:=$e.atMin
			End if
		End if
	End for each
	If ($openID>0)
		$down+=$to-(($since>$from) ? $since : $from)
	End if
	return 1-($down/($connectorIDs.length*($to-$from)))

// One row per station for the window: sessions, energy, utilisation, revenue, energy cost, margin, availability.
Function performance($from : Integer; $to : Integer) : Collection
	var $rows : Collection:=[]
	var $owner : Object:={}
	var $station : cs.StationEntity
	For each ($station; ds.Station.all().orderBy("name"))
		var $ids : Collection:=$station.connectors().extract("ID")
		var $row : Object:={stationID: $station.ID; name: $station.name; town: $station.town; siteType: $station.siteType; connectors: $ids.length; sessions: 0; kWh: 0; minutes: 0; revenue: 0; cost: cs.Energy.me.unitCost($station.ID); availability: This.availability($ids; $from; $to)}
		var $id : Integer
		For each ($id; $ids)
			$owner[String($id)]:=$row
		End for each
		$rows.push($row)
	End for each
	var $s : Object
	For each ($s; ds.ChargingSession.query("startMin >= :1 and startMin < :2 and status # :3"; $from; $to; "Active").toCollection("connectorID,startMin,endMin,energyKWh,netAmount"))
		$row:=$owner[String($s.connectorID)]
		$row.sessions+=1
		$row.kWh+=$s.energyKWh
		$row.minutes+=$s.endMin-$s.startMin
		$row.revenue+=$s.netAmount
	End for each
	For each ($row; $rows)
		$row.utilisation:=$row.minutes/($row.connectors*($to-$from))
		$row.margin:=$row.revenue-($row.kWh*$row.cost)
	End for each
	return $rows

// Occupied connector-minutes per weekday and hour, as a share of capacity. $stationID 0 means the network.
Function heatmap($stationID : Integer; $from : Integer; $to : Integer) : Collection
	var $cells : Collection:=[]
	$cells.resize(168; 0)
	var $sessions : cs.ChargingSessionSelection:=ds.ChargingSession.query("startMin >= :1 and startMin < :2 and status # :3"; $from; $to; "Active")
	var $connectors : Integer:=ds.Connector.all().length
	If ($stationID>0)
		$sessions:=$sessions.query("connector.charger.stationID = :1"; $stationID)
		$connectors:=ds.Station.get($stationID).connectors().length
	End if
	var $s : Object
	For each ($s; $sessions.toCollection("startMin,endMin"))
		var $t : Integer:=$s.startMin
		While ($t<$s.endMin)
			var $next : Integer:=(($t\60)+1)*60
			$next:=($next>$s.endMin) ? $s.endMin : $next
			var $i : Integer:=(cs.Clock.me.weekday($t)*24)+cs.Clock.me.hour($t)
			$cells[$i]:=$cells[$i]+($next-$t)
			$t:=$next
		End while
	End for each
	var $capacity : Real:=($connectors*60)*(($to-$from)/10080)
	For ($i; 0; 167)
		$cells[$i]:=$cells[$i]/$capacity
	End for
	return $cells

// Energy and revenue per day (or per week for long windows).
Function trend($stationID : Integer; $from : Integer; $to : Integer; $stepDays : Integer) : Collection
	var $out : Collection:=[]
	var $step : Integer:=$stepDays*1440
	var $t : Integer
	For ($t; $from; $to-1; $step)
		$out.push({fromMin: $t; kWh: 0; revenue: 0; sessions: 0})
	End for
	var $sessions : cs.ChargingSessionSelection:=ds.ChargingSession.query("startMin >= :1 and startMin < :2 and status # :3"; $from; $to; "Active")
	If ($stationID>0)
		$sessions:=$sessions.query("connector.charger.stationID = :1"; $stationID)
	End if
	var $s : Object
	For each ($s; $sessions.toCollection("startMin,energyKWh,netAmount"))
		var $cell : Object:=$out[($s.startMin-$from)\$step]
		$cell.kWh+=$s.energyKWh
		$cell.revenue+=$s.netAmount
		$cell.sessions+=1
	End for each
	return $out

Function tiles($now : Integer) : Object
	var $today : Integer:=cs.Clock.me.dayStart($now)
	var $all : Integer:=ds.Connector.all().length
	var $down : Integer:=ds.Connector.query("status = :1 or status = :2"; "Faulted"; "Offline").length
	return {usable: $all-$down; connectors: $all; charging: ds.Connector.query("status = :1"; "Charging").length; revenue7: ds.ChargingSession.query("startMin >= :1 and status # :2"; $today-(7*1440); "Active").sum("netAmount"); openOrders: ds.WorkOrder.query("status # :1 and status # :2"; "Completed"; "Cancelled").length}

// What needs a decision now, most urgent first.
Function attention($now : Integer) : Collection
	var $out : Collection:=[]
	var $w : cs.WorkOrderEntity
	For each ($w; ds.WorkOrder.query("status # :1 and status # :2 and dueMin < :3"; "Completed"; "Cancelled"; $now))
		$out.push({rank: 1; kind: "Overdue"; text: $w.station.name+": "+$w.title; page: 4; id: $w.ID})
	End for each
	For each ($w; ds.WorkOrder.query("status = :1 and dueMin >= :2 and dueMin < :3"; "Open"; $now; $now+2880).orderBy("dueMin"))
		$out.push({rank: 2; kind: "Assign"; text: $w.station.name+": "+$w.title; page: 4; id: $w.ID})
	End for each
	var $p : cs.EnergyPurchaseEntity
	For each ($p; ds.EnergyPurchase.query("status = :1"; "Received"))
		If (Abs(cs.Energy.me.variance($p))>cs.Energy.me.tolerance)
			$out.push({rank: 3; kind: "Energy"; text: $p.station.name+": supplier bill "+String(Round(cs.Energy.me.variance($p)*100; 1))+" % over metered"; page: 6; id: $p.ID})
		End if
	End for each
	var $held : Integer:=cs.Billing.me.exceptions(cs.Clock.me.monthStart($now; -1); cs.Clock.me.monthStart($now; 0)).length
	If ($held>0)
		$out.push({rank: 4; kind: "Billing"; text: String($held)+" session(s) held out of the "+cs.Clock.me.monthLabel(cs.Clock.me.monthStart($now; -1))+" run"; page: 5; id: 0})
	End if
	var $i : cs.InvoiceEntity
	For each ($i; ds.Invoice.query("status = :1 and dueMin < :2"; "Issued"; $now).orderBy("dueMin"))
		$out.push({rank: 5; kind: "Unpaid"; text: $i.number+" "+$i.customer.name+", "+cs.Money.me.text($i.balance); page: 5; id: $i.ID})
	End for each
	return $out.orderBy("rank asc")
