// Currency rules in one place: pounds sterling, whole pence, half away from zero.
singleton Class constructor()

Function round2($value : Real) : Real
	return Round($value; 2)

Function text($value : Real) : Text
	return (($value<0) ? "−£" : "£")+String(Abs($value); "###,###,##0.00")

Function whole($value : Real) : Text
	return (($value<0) ? "−£" : "£")+String(Abs($value); "###,###,##0")

// Energy prices are quoted in pence, as drivers see them.
Function pence($pounds : Real) : Text
	return String($pounds*100; "##0.0")+"p"
