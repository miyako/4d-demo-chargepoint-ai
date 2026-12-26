// Prices a charging session against one published tariff version.
// Energy is spread evenly over the charging minutes, split at tariff-band boundaries, and each part is
// rounded to the penny. The contract discount applies to energy only.
property cache : Object

singleton Class constructor()
	This.cache:={}

Function forget($versionID : Integer)
	OB REMOVE(This.cache; String($versionID))

// {Weekday: [24 × {price; label}]; Weekend: […]}; an uncovered hour stays Null.
Function grid($versionID : Integer) : Object
	var $key : Text:=String($versionID)
	If (This.cache[$key]=Null)
		This.cache[$key]:=This.gridOf(ds.TariffBand.query("versionID = :1"; $versionID).toCollection("dayKind,fromHour,toHour,label,pricePerKWh"))
	End if
	return This.cache[$key]

Function gridOf($bands : Collection) : Object
	var $grid : Object:={Weekday: []; Weekend: []}
	$grid.Weekday.resize(24)
	$grid.Weekend.resize(24)
	var $b : Object
	For each ($b; $bands)
		var $h : Integer
		For ($h; $b.fromHour; $b.toHour-1)
			$grid[$b.dayKind][$h]:={price: $b.pricePerKWh; label: $b.label}
		End for
	End for each
	return $grid

// $s: {startMin; chargeEndMin; endMin; energyKWh}   $v: tariff version (record or object)
Function rate($s : Object; $v : Object; $discountPct : Real) : Object
	return This.rateWith(This.grid($v.ID); $s; $v; $discountPct)

Function rateWith($grid : Object; $s : Object; $v : Object; $discountPct : Real) : Object
	var $parts : Collection:=[]
	var $length : Integer:=$s.chargeEndMin-$s.startMin
	var $t : Integer:=$s.startMin
	While ($t<$s.chargeEndMin)
		var $next : Integer:=(($t\60)+1)*60
		$next:=($next>$s.chargeEndMin) ? $s.chargeEndMin : $next
		var $cell : Object:=$grid[cs.Clock.me.dayKind($t)][cs.Clock.me.hour($t)]
		If ($cell=Null)
			throw(1101; "The tariff has no price for "+cs.Clock.me.label($t)+".")
		End if
		var $part : Object:=$parts.find(Formula(($1.value.label=$2.label) && ($1.value.price=$2.price)); $cell)
		If ($part=Null)
			$part:={label: $cell.label; price: $cell.price; minutes: 0; kWh: 0; amount: 0}
			$parts.push($part)
		End if
		$part.minutes+=$next-$t
		$t:=$next
	End while
	var $left : Real:=$s.energyKWh
	var $energy : Real:=0
	var $i : Integer
	For ($i; 0; $parts.length-1)
		$part:=$parts[$i]
		$part.kWh:=($i=($parts.length-1)) ? Round($left; 3) : Round(($s.energyKWh*$part.minutes)/$length; 3)
		$left:=$left-$part.kWh
		$part.amount:=Round($part.kWh*$part.price; 2)
		$energy+=$part.amount
	End for
	var $idle : Integer:=($s.endMin-$s.chargeEndMin)-$v.idleGraceMin
	var $out : Object:={bands: $parts; energyAmount: Round($energy; 2); discountAmount: Round(($energy*$discountPct)/100; 2); idleAmount: ($idle>0) ? Round($idle*$v.idleFeePerMin; 2) : 0; sessionFee: $v.sessionFee}
	$out.netAmount:=Round((($out.energyAmount-$out.discountAmount)+$out.idleAmount)+$out.sessionFee; 2)
	return $out
