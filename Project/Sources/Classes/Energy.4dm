// Energy bought for each station, matched against the energy its meters delivered.
property tolerance; costs : Variant

singleton Class constructor()
	This.tolerance:=0.08  // charger and cable losses normally stay under 8 %

Function delivered($stationID : Integer; $from : Integer; $to : Integer) : Real
	return Num(ds.ChargingSession.query("connector.charger.stationID = :1 and startMin >= :2 and startMin < :3 and status # :4"; $stationID; $from; $to; "Active").sum("energyKWh"))

// Share by which the supplier's figure exceeds the metered one.
Function variance($p : cs.EnergyPurchaseEntity) : Real
	var $metered : Real:=This.delivered($p.stationID; $p.periodFromMin; $p.periodToMin)
	return ($metered>0) ? (($p.billedKWh-$metered)/$metered) : 1

// Net purchase cost per delivered kWh, from the latest purchase that is not in dispute.
Function unitCost($stationID : Integer) : Real
	var $p : cs.EnergyPurchaseEntity:=ds.EnergyPurchase.query("stationID = :1 and status # :2"; $stationID; "Disputed").orderBy("periodFromMin desc").first()
	If ($p=Null)
		return 0.24
	End if
	var $metered : Real:=This.delivered($stationID; $p.periodFromMin; $p.periodToMin)
	return ($metered>0) ? ($p.amount/$metered) : $p.unitRate

Function averageCost($planID : Integer) : Real
	var $sum : Real:=0
	var $stations : cs.StationSelection:=ds.Station.query("planID = :1"; $planID)
	var $s : cs.StationEntity
	For each ($s; $stations)
		$sum+=This.unitCost($s.ID)
	End for each
	return ($stations.length=0) ? 0 : ($sum/$stations.length)

Function decide($p : cs.EnergyPurchaseEntity; $status : Text; $remark : Text; $atMin : Integer; $actor : Text) : Object
	$p.reload()
	If ($p.status="Approved")
		return {success: False; message: $p.reference+" is already approved for payment."}
	End if
	If ($status="Disputed") && ($remark="")
		return {success: False; message: "Say why the bill is disputed; the supplier will see it."}
	End if
	var $v : Real:=This.variance($p)
	If ($status="Approved") && (Abs($v)>This.tolerance) && ($remark="")
		return {success: False; message: "The bill differs from the meters by "+String(Round($v*100; 1))+" %, more than the "+String(This.tolerance*100)+" % allowed. Give a reason to approve it, or dispute it."}
	End if
	return cs.Db.me.atomic(Formula(cs.Energy.me._decide($p; $status; $remark; $atMin; $actor)))

Function _decide($p : cs.EnergyPurchaseEntity; $status : Text; $remark : Text; $atMin : Integer; $actor : Text) : Object
	$p.status:=$status
	$p.remark:=$remark
	$p.decidedMin:=$atMin
	cs.Db.me.save($p)
	cs.Audit.me.log("EnergyPurchase"; $p.ID; $status; $p.reference+(($remark="") ? "" : (": "+$remark)); $atMin; $actor)
	return {}

// Supplier bill against meters against sales, one row per station.
Function reconciliation($from : Integer; $to : Integer) : Collection
	var $rows : Collection:=[]
	var $p : cs.EnergyPurchaseEntity
	For each ($p; ds.EnergyPurchase.query("periodFromMin = :1"; $from).orderBy("station.name"))
		var $sessions : cs.ChargingSessionSelection:=ds.ChargingSession.query("connector.charger.stationID = :1 and startMin >= :2 and startMin < :3 and status # :4"; $p.stationID; $from; $to; "Active")
		var $kWh : Real:=Num($sessions.sum("energyKWh"))
		var $sales : Real:=Num($sessions.sum("netAmount"))
		var $loss : Real:=($kWh>0) ? (($p.billedKWh-$kWh)/$kWh) : 1
		$rows.push({id: $p.ID; station: $p.station.name; stationID: $p.stationID; reference: $p.reference; supplier: $p.supplier.name; billedKWh: $p.billedKWh; metered: Round($kWh; 1); loss: $loss; amount: $p.amount; sales: Round($sales; 2); margin: Round($sales-$p.amount; 2); status: $p.status; flag: (Abs($loss)>This.tolerance)})
	End for each
	return $rows
