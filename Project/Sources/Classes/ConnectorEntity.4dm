Class extends Entity

Function get station() : cs.StationEntity
	return This.charger.station

Function get title() : Text
	return This.plug+" "+String(This.powerKW)+" kW · "+This.code

Function activeSession() : cs.ChargingSessionEntity
	return ds.ChargingSession.query("connectorID = :1 and status = :2"; This.ID; "Active").first()

Function openFaults() : cs.FaultSelection
	return ds.Fault.query("connectorID = :1 and status # :2"; This.ID; "Resolved")
