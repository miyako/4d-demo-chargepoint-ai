// Distances and the bundled base map.
property base : Variant

singleton Class constructor()
	This.base:=Null

Function map() : Object
	If (This.base=Null)
		This.base:=JSON Parse(File("/RESOURCES/geo/peninsula.json").getText())
	End if
	return This.base

Function x($lon : Real) : Real
	return ($lon-This.map().west)*This.map().kx

Function y($lat : Real) : Real
	return (This.map().north-$lat)*This.map().ky

// Great-circle distance in kilometres.
Function km($lat1 : Real; $lon1 : Real; $lat2 : Real; $lon2 : Real) : Real
	var $k : Real:=Pi/180
	var $a : Real:=(Sin((($lat2-$lat1)*$k)/2)^2)+((Cos($lat1*$k)*Cos($lat2*$k))*(Sin((($lon2-$lon1)*$k)/2)^2))
	return 12742*Arctan(Square root($a)/Square root(1-$a))

// Driving estimate: 1.35 × straight line at 60 km/h, never under 10 minutes between different sites.
Function travelMin($lat1 : Real; $lon1 : Real; $lat2 : Real; $lon2 : Real) : Integer
	var $km : Real:=This.km($lat1; $lon1; $lat2; $lon2)
	If ($km<0.2)
		return 0
	End if
	var $min : Integer:=Round($km*1.35; 0)
	return ($min<10) ? 10 : $min
