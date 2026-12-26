// Replays recorded sessions of one tariff plan against proposed prices.
// Energy moves with price by a constant elasticity, hour by hour; elasticity 0 reproduces history.
singleton Class constructor()

// $p: {planID; fromMin; toMin; bands; idleFeePerMin; idleGraceMin; sessionFee; elasticity}
Function run($p : Object) : Object
	var $sessions : Collection:=ds.ChargingSession.query("connector.charger.station.planID = :1 and startMin >= :2 and startMin < :3 and status # :4"; $p.planID; $p.fromMin; $p.toMin; "Active").toCollection("ID,startMin,chargeEndMin,endMin,energyKWh,netAmount,energyAmount,discountAmount,customerID,tariffVersionID,connectorID")
	var $new : Object:=cs.Rating.me.gridOf($p.bands)
	var $hours : Collection:=[]
	var $h : Integer
	For ($h; 0; 23)
		$hours.push({kWh: 0; newKWh: 0; revenue: 0; newRevenue: 0})
	End for
	var $by : Object:={}
	var $out : Object:={sessions: $sessions.length; kWh: 0; newKWh: 0; revenue: 0; newRevenue: 0; hours: $hours}
	var $s : Object
	For each ($s; $sessions)
		var $old : Object:=cs.Rating.me.grid($s.tariffVersionID)
		var $length : Integer:=$s.chargeEndMin-$s.startMin
		var $keep : Real:=($s.energyAmount>0) ? (1-($s.discountAmount/$s.energyAmount)) : 1
		var $energy : Real:=0
		var $moved : Real:=0
		var $t : Integer:=$s.startMin
		While ($t<$s.chargeEndMin)
			var $next : Integer:=(($t\60)+1)*60
			$next:=($next>$s.chargeEndMin) ? $s.chargeEndMin : $next
			$h:=cs.Clock.me.hour($t)
			var $kind : Text:=cs.Clock.me.dayKind($t)
			var $was : Real:=$old[$kind][$h].price
			var $price : Real:=($new[$kind][$h]=Null) ? $was : $new[$kind][$h].price
			var $kWh : Real:=($s.energyKWh*($next-$t))/$length
			var $after : Real:=($p.elasticity=0) ? $kWh : ($kWh*(($price/$was)^$p.elasticity))
			var $cell : Object:=$hours[$h]
			$cell.kWh+=$kWh
			$cell.newKWh+=$after
			$cell.revenue+=($kWh*$was)*$keep
			$cell.newRevenue+=($after*$price)*$keep
			$energy+=($after*$price)*$keep
			$moved+=$after
			$t:=$next
		End while
		var $idle : Integer:=($s.endMin-$s.chargeEndMin)-$p.idleGraceMin
		var $net : Real:=($energy+(($idle>0) ? ($idle*$p.idleFeePerMin) : 0))+$p.sessionFee
		$out.kWh+=$s.energyKWh
		$out.newKWh+=$moved
		$out.revenue+=$s.netAmount
		$out.newRevenue+=$net
		var $key : Text:=String($s.customerID)
		If ($by[$key]=Null)
			$by[$key]:={customerID: $s.customerID; before: 0; after: 0}
		End if
		$by[$key].before+=$s.netAmount
		$by[$key].after+=$net
	End for each
	var $cost : Real:=cs.Energy.me.averageCost($p.planID)
	$out.unitCost:=$cost
	$out.margin:=$out.revenue-($out.kWh*$cost)
	$out.newMargin:=$out.newRevenue-($out.newKWh*$cost)
	$out.customers:=[]
	For each ($key; $by)
		var $c : Object:=$by[$key]
		$out.customers.push({name: ds.Customer.get($c.customerID).name; before: Round($c.before; 2); after: Round($c.after; 2); change: Round($c.after-$c.before; 2)})
	End for each
	$out.customers:=$out.customers.orderBy("change desc")
	return $out
