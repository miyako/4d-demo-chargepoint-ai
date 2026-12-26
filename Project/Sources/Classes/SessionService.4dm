// Charging sessions: Active → Completed → Billed. The connector state moves in the same transaction.
singleton Class constructor()

Function start($connector : cs.ConnectorEntity; $customer : cs.CustomerEntity; $channel : Text; $atMin : Integer; $actor : Text) : Object
	If ($connector=Null) || ($customer=Null)
		return {success: False; message: "Choose a connector and a customer."}
	End if
	return cs.Db.me.atomic(Formula(cs.SessionService.me._start($connector.ID; $customer; $channel; $atMin; $actor)))

Function _start($connectorID : Integer; $customer : cs.CustomerEntity; $channel : Text; $atMin : Integer; $actor : Text) : Object
	var $c : cs.ConnectorEntity:=ds.Connector.get($connectorID)
	If (Not($c.lock(dk reload if stamp changed).success))
		throw(1201; $c.code+" is being changed by another user. Try again.")
	End if
	Try
		If ($c.status#"Available") || ($c.activeSession()#Null)
			throw(1202; $c.code+" is "+Lowercase($c.status)+"; a session cannot start.")
		End if
		var $contract : cs.ContractEntity:=cs.Billing.me.contractAt($customer; $atMin)
		If ($customer.kind#"Walk-up") && ($contract=Null)
			throw(1203; $customer.name+" has no contract in force.")
		End if
		var $v : cs.TariffVersionEntity:=cs.TariffService.me.versionAt($c.station.planID; $atMin)
		var $s : cs.ChargingSessionEntity:=ds.ChargingSession.new()
		$s.number:="S-"+String(cs.Db.me.nextNumber("session"); "000000")
		$s.connector:=$c
		$s.customer:=$customer
		If ($contract#Null)
			$s.contract:=$contract
		End if
		$s.tariffVersion:=$v
		$s.startMin:=$atMin
		$s.meterStart:=$c.meterKWh
		$s.channel:=$channel
		$s.status:="Active"
		cs.Db.me.save($s)
		cs.Network.me.setStatus($c; "Charging"; $s.number; $atMin; $actor)
	Catch
		var $error : Object:=Last errors[0]
		$c.unlock()
		throw($error.errCode; $error.message)
	End try
	$c.unlock()
	return {sessionID: $s.ID}

// Ends, meters and rates a session. Repeating the call on a finished session changes nothing.
Function stop($session : cs.ChargingSessionEntity; $kWh : Real; $chargeEndMin : Integer; $endMin : Integer; $actor : Text) : Object
	$session.reload()
	If ($session.status#"Active")
		return {success: True; unchanged: True; netAmount: $session.netAmount}
	End if
	If ($kWh<=0) || ($chargeEndMin<=$session.startMin) || ($endMin<$chargeEndMin)
		return {success: False; message: "Enter energy above zero and an end after the start."}
	End if
	return cs.Db.me.atomic(Formula(cs.SessionService.me._stop($session; $kWh; $chargeEndMin; $endMin; $actor)))

Function _stop($s : cs.ChargingSessionEntity; $kWh : Real; $chargeEndMin : Integer; $endMin : Integer; $actor : Text) : Object
	$s.energyKWh:=Round($kWh; 3)
	$s.chargeEndMin:=$chargeEndMin
	$s.endMin:=$endMin
	$s.meterEnd:=Round($s.meterStart+$s.energyKWh; 3)
	var $r : Object:=cs.Rating.me.rate($s; $s.tariffVersion; ($s.contract=Null) ? 0 : $s.contract.discountPct)
	$s.energyAmount:=$r.energyAmount
	$s.discountAmount:=$r.discountAmount
	$s.idleAmount:=$r.idleAmount
	$s.sessionFee:=$r.sessionFee
	$s.netAmount:=$r.netAmount
	$s.status:=($s.customer.kind="Walk-up") ? "Billed" : "Completed"  // card payments settle at the charger
	cs.Db.me.save($s)
	var $b : Object
	For each ($b; $r.bands)
		var $band : cs.SessionBandEntity:=ds.SessionBand.new()
		$band.session:=$s
		$band.label:=$b.label
		$band.kWh:=$b.kWh
		$band.price:=$b.price
		$band.amount:=$b.amount
		cs.Db.me.save($band)
	End for each
	var $c : cs.ConnectorEntity:=ds.Connector.get($s.connectorID)
	$c.meterKWh:=$s.meterEnd
	cs.Network.me.setStatus($c; "Available"; $s.number+" ended"; $endMin; $actor)
	return {netAmount: $r.netAmount}
