Class extends Entity

Function connectors() : cs.ConnectorSelection
	return This.chargers.connectors

// Worst operational state first, as shown on the map.
Function get health() : Text
	var $all : cs.ConnectorSelection:=This.connectors()
	var $down : Integer:=$all.query("status = :1 or status = :2"; "Faulted"; "Offline").length
	Case of
		: ($down=0)
			return "Healthy"
		: ($down=$all.length)
			return "Down"
		Else
			return "Reduced"
	End case
