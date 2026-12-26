// SVG pictures drawn from stored records: map, charts and the dispatch board.
property source : Text  // the last document drawn; tool4d cannot render SVG, so tests read this instead

singleton Class constructor()

Function esc($text : Text) : Text
	return Replace string(Replace string(Replace string(Replace string($text; "&"; "&amp;"); "<"; "&lt;"); ">"; "&gt;"); "\""; "&quot;")

Function n($value : Real) : Text
	return Replace string(String(Round($value; 2)); ","; ".")

Function picture($width : Integer; $height : Integer; $body : Text) : Picture
	var $svg : Text:="<svg xmlns=\"http://www.w3.org/2000/svg\" width=\""+String($width)+"\" height=\""+String($height)+"\" viewBox=\"0 0 "+String($width)+" "+String($height)+"\" font-family=\"Helvetica Neue, Helvetica\">"+$body+"</svg>"
	This.source:=$svg
	var $picture : Picture
	var $root : Text:=DOM Parse XML variable($svg)
	If (OK=1)
		SVG EXPORT TO PICTURE($root; $picture; Copy XML data source)
		DOM CLOSE XML($root)
	End if
	return $picture

Function rect($x : Real; $y : Real; $w : Real; $h : Real; $fill : Text; $extra : Text) : Text
	return "<rect x=\""+This.n($x)+"\" y=\""+This.n($y)+"\" width=\""+This.n(($w<0) ? 0 : $w)+"\" height=\""+This.n(($h<0) ? 0 : $h)+"\" fill=\""+$fill+"\" "+$extra+"/>"

Function text($x : Real; $y : Real; $value : Text; $size : Integer; $fill : Text; $extra : Text) : Text
	return "<text x=\""+This.n($x)+"\" y=\""+This.n($y)+"\" font-size=\""+String($size)+"\" fill=\""+$fill+"\" "+$extra+">"+This.esc($value)+"</text>"

Function line($x1 : Real; $y1 : Real; $x2 : Real; $y2 : Real; $stroke : Text; $extra : Text) : Text
	return "<line x1=\""+This.n($x1)+"\" y1=\""+This.n($y1)+"\" x2=\""+This.n($x2)+"\" y2=\""+This.n($y2)+"\" stroke=\""+$stroke+"\" "+$extra+"/>"

Function circle($x : Real; $y : Real; $r : Real; $fill : Text; $extra : Text) : Text
	return "<circle cx=\""+This.n($x)+"\" cy=\""+This.n($y)+"\" r=\""+This.n($r)+"\" fill=\""+$fill+"\" "+$extra+"/>"

// Blend two #RRGGBB colours; 0 gives $a, 1 gives $b.
Function mix($a : Text; $b : Text; $share : Real) : Text
	var $out : Text:="#"
	var $i : Integer
	For ($i; 2; 6; 2)
		var $u : Integer:=This.hex(Substring($a; $i; 2))
		var $v : Integer:=This.hex(Substring($b; $i; 2))
		var $c : Integer:=Round($u+(($v-$u)*$share); 0)
		$out+=Substring("0123456789ABCDEF"; ($c\16)+1; 1)+Substring("0123456789ABCDEF"; ($c%16)+1; 1)
	End for
	return $out

Function hex($pair : Text) : Integer
	var $digits : Text:="0123456789ABCDEF"
	return ((Position(Substring($pair; 1; 1); $digits)-1)*16)+(Position(Substring($pair; 2; 1); $digits)-1)

// ------------------------------------------------------------------ map
// $view: {width; height; zoom; cx; cy}: base-map units at the centre of the picture.
Function mapScale($view : Object) : Real
	return 0.88*$view.zoom

Function mapX($view : Object; $lon : Real) : Real
	return ($view.width/2)+((cs.Geo.me.x($lon)-$view.cx)*This.mapScale($view))

Function mapY($view : Object; $lat : Real) : Real
	return ($view.height/2)+((cs.Geo.me.y($lat)-$view.cy)*This.mapScale($view))

Function map($view : Object; $stations : Collection; $layer : Text; $selectedID : Integer; $public : Collection; $labels : Boolean; $t : Object) : Picture
	var $k : Real:=This.mapScale($view)
	var $base : Object:=cs.Geo.me.map()
	var $s : Text:=This.rect(0; 0; $view.width; $view.height; $t.sea; "id=\"sea\"")
	$s+="<g transform=\"translate("+This.n(($view.width/2)-($view.cx*$k))+" "+This.n(($view.height/2)-($view.cy*$k))+") scale("+This.n($k)+")\">"
	$s+="<path id=\"land\" d=\""+$base.land+"\" fill=\""+$t.land+"\" stroke=\""+$t.coast+"\" stroke-width=\""+This.n(1/$k)+"\"/>"
	$s+="<path id=\"roads\" d=\""+$base.roads+"\" fill=\"none\" stroke=\""+$t.road+"\" stroke-width=\""+This.n(2/$k)+"\"/></g>"
	var $p : Object
	For each ($p; $public)
		var $px : Real:=This.mapX($view; $p.lon)
		var $py : Real:=This.mapY($view; $p.lat)
		If ($px>0) && ($px<$view.width) && ($py>0) && ($py<$view.height)
			$s+=This.circle($px; $py; 2.5; $t.off; "fill-opacity=\"0.65\"")
		End if
	End for each
	var $top : Real:=0
	var $row : Object
	For each ($row; $stations)
		$top:=($row.value>$top) ? $row.value : $top
	End for each
	// Names go last, each on the first free side of its circle; one that fits nowhere is left out.
	var $names : Text:=""
	var $taken : Collection:=[{x1: 14; y1: 12; x2: 326; y2: 262}; {x1: 830; y1: 554; x2: 880; y2: 654}]  // panels over the map
	For each ($row; $stations)
		var $x : Real:=This.mapX($view; $row.lon)
		var $y : Real:=This.mapY($view; $row.lat)
		$taken.push({x1: $x-13; y1: $y-13; x2: $x+13; y2: $y+13})
	End for each
	For each ($row; $stations.orderBy("lat desc"))
		$x:=This.mapX($view; $row.lon)
		$y:=This.mapY($view; $row.lat)
		If ($x>(-30)) && ($x<($view.width+30)) && ($y>(-30)) && ($y<($view.height+30))
			var $id : Text:="id=\"s_"+String($row.id)+"\" "
			var $on : Boolean:=($row.id=$selectedID)
			If ($layer="Status")
				var $r : Real:=11
				var $fill : Text:=($row.health="Healthy") ? $t.good : (($row.health="Down") ? $t.bad : $t.warn)
			Else
				$r:=7+(13*Square root(($top>0) ? ($row.value/$top) : 0))
				$fill:=$t.accent
			End if
			If ($on)
				$s+=This.circle($x; $y; $r+6; "none"; $id+"stroke=\""+$t.ink+"\" stroke-width=\"2.5\"")
			End if
			$s+=This.circle($x; $y; $r; $fill; $id+"stroke=\""+$t.land+"\" stroke-width=\"2\"")
			If ($layer="Status")
				$s+=This.text($x; $y+4; String($row.free); 11; $t.onMark; $id+"text-anchor=\"middle\" font-weight=\"bold\"")
			End if
			If ($on || ($labels && (($view.zoom>=1.8) || $row.major)))
				var $w : Real:=Length($row.name)*(($on) ? 6.4 : 5.9)
				var $gap : Real:=$r+(($on) ? 11 : 5)
				var $try : Object
				var $placed : Boolean:=False
				For each ($try; [{x: $x+$gap; y: $y+4}; {x: $x-($gap+$w); y: $y+4}; {x: $x-($w/2); y: $y-($gap+3)}; {x: $x-($w/2); y: $y+$gap+9}]) Until ($placed)
					var $box : Object:={x1: $try.x; y1: $try.y-10; x2: $try.x+$w; y2: $try.y+3}
					$placed:=($box.x1>2) && ($box.x2<($view.width-2)) && ($taken.find(Formula(($1.value.x1<$2.x2) && ($1.value.x2>$2.x1) && ($1.value.y1<$2.y2) && ($1.value.y2>$2.y1)); $box)=Null)
					If ($placed)
						$taken.push($box)
						var $bold : Text:=($on) ? "font-weight=\"bold\"" : ""
						$names+=This.text($try.x; $try.y; $row.name; 11; $t.land; $bold+" stroke=\""+$t.land+"\" stroke-width=\"3\"")+This.text($try.x; $try.y; $row.name; 11; $t.ink; $id+$bold)
					End if
				End for each
			End if
		End if
	End for each
	$s+=$names+This.text($view.width-8; $view.height-8; $base.attribution; 9; $t.muted; "text-anchor=\"end\"")
	return This.picture($view.width; $view.height; $s)

// ------------------------------------------------------------------ charts
Function heatmap($cells : Collection; $width : Integer; $height : Integer; $t : Object) : Picture
	var $cw : Real:=($width-36)/24
	var $ch : Real:=($height-18)/7
	var $max : Real:=$cells.max()
	var $s : Text:=""
	var $d; $h : Integer
	var $names : Collection:=["Mon"; "Tue"; "Wed"; "Thu"; "Fri"; "Sat"; "Sun"]
	For ($d; 0; 6)
		$s+=This.text(0; ($d*$ch)+($ch/2)+4; $names[$d]; 11; $t.muted; "")
		For ($h; 0; 23)
			var $v : Real:=$cells[(($d*24)+$h)]
			var $share : Real:=($max>0) ? ($v/$max) : 0
			$s+=This.rect(36+($h*$cw); $d*$ch; $cw-2; $ch-2; This.mix($t.alt; $t.accent; $share); "rx=\"3\" id=\"h_"+String(($d*24)+$h)+"\"")
			If ($cw>24) && ($ch>17)
				$s+=This.text(36+($h*$cw)+(($cw-2)/2); ($d*$ch)+($ch/2)+3; String(Round($v*100; 0)); 9; ($share>0.55) ? $t.onMark : $t.muted; "text-anchor=\"middle\" id=\"h_"+String(($d*24)+$h)+"\"")
			End if
		End for
	End for
	For ($h; 0; 23; 3)
		$s+=This.text(36+($h*$cw); $height-4; String($h; "00"); 10; $t.muted; "")
	End for
	return This.picture($width; $height; $s)

// Bars from {value; label}; ids b_0, b_1 … for drill-down.
Function bars($rows : Collection; $width : Integer; $height : Integer; $unit : Text; $t : Object) : Picture
	var $max : Real:=($rows.length=0) ? 0 : $rows.max("value")
	If ($max<=0)
		return This.picture($width; $height; This.text(0; 20; "No data for this period."; 12; $t.muted; ""))
	End if
	var $base : Real:=$height-18
	var $step : Real:=($width-44)/$rows.length
	var $s : Text:=""
	var $g : Integer
	For ($g; 0; 2)
		var $gy : Real:=$base-(($base-12)*($g/2))
		$s+=This.line(44; $gy; $width; $gy; $t.line; "")
		$s+=This.text(40; $gy+4; String(Round(($max*$g)/2; ($max<10) ? 1 : 0); ($max<10) ? "#0.0" : "###,##0"); 10; $t.muted; "text-anchor=\"end\"")
	End for
	$s+=This.text(44; 9; $unit; 10; $t.muted; "")
	var $every : Integer:=Int($rows.length/8)+1
	var $i : Integer
	For ($i; 0; $rows.length-1)
		var $h : Real:=(($base-12)*$rows[$i].value)/$max
		$s+=This.rect(44+($i*$step)+1; $base-$h; $step-2; $h; ($rows[$i].mark=True) ? $t.warn : $t.accent; "rx=\"2\" id=\"b_"+String($i)+"\"")
		If (($i%$every)=0)
			$s+=This.text(44+($i*$step); $height-4; $rows[$i].label; 10; $t.muted; "")
		End if
	End for
	return This.picture($width; $height; $s)

// Two 24-hour price profiles: weekday above, weekend below.
Function tariff($grid : Object; $width : Integer; $height : Integer; $t : Object) : Picture
	var $top : Real:=0.01
	var $kind : Text
	var $h : Integer
	For each ($kind; ["Weekday"; "Weekend"])
		For ($h; 0; 23)
			If ($grid[$kind][$h]#Null) && ($grid[$kind][$h].price>$top)
				$top:=$grid[$kind][$h].price
			End if
		End for
	End for each
	var $s : Text:=""
	var $half : Real:=$height/2
	var $cw : Real:=($width-4)/24
	var $n : Integer:=0
	For each ($kind; ["Weekday"; "Weekend"])
		var $base : Real:=($n*$half)+$half-16
		$s+=This.text(2; ($n*$half)+11; $kind; 11; $t.muted; "font-weight=\"bold\"")
		var $last : Text:=""
		For ($h; 0; 23)
			var $cell : Object:=$grid[$kind][$h]
			var $x : Real:=2+($h*$cw)
			If ($cell=Null)
				$s+=This.rect($x; $base-20; $cw; 20; "none"; "stroke=\""+$t.bad+"\" stroke-dasharray=\"3 3\"")
				$last:=""
			Else
				var $bar : Real:=($half-46)*($cell.price/$top)
				$s+=This.rect($x; $base-$bar; $cw+0.3; $bar; This.mix($t.line; $t.accent; $cell.price/$top); "")
				If (($cell.label+String($cell.price))#$last)
					$s+=This.text($x+2; $base-$bar-5; cs.Money.me.pence($cell.price); 10; $t.ink; "font-weight=\"bold\"")
					$last:=$cell.label+String($cell.price)
				End if
			End if
			If (($h%4)=0)
				$s+=This.text($x; $base+12; String($h; "00"); 9; $t.muted; "")
			End if
		End for
		$n+=1
	End for each
	return This.picture($width; $height; $s)

// Hourly energy: recorded (outline) against simulated (filled).
Function simulation($hours : Collection; $width : Integer; $height : Integer; $t : Object) : Picture
	var $max : Real:=1
	var $c : Object
	For each ($c; $hours)
		$max:=($c.kWh>$max) ? $c.kWh : $max
		$max:=($c.newKWh>$max) ? $c.newKWh : $max
	End for each
	var $s : Text:=""
	var $cw : Real:=($width-4)/24
	var $base : Real:=$height-16
	var $h : Integer
	For ($h; 0; 23)
		var $a : Real:=(($base-16)*$hours[$h].kWh)/$max
		var $b : Real:=(($base-16)*$hours[$h].newKWh)/$max
		$s+=This.rect(2+($h*$cw)+1; $base-$b; $cw-3; $b; $t.accent; "fill-opacity=\"0.75\" rx=\"2\"")
		$s+=This.line(2+($h*$cw); $base-$a; 2+($h*$cw)+$cw-1; $base-$a; $t.ink; "stroke-width=\"2\"")
		If (($h%4)=0)
			$s+=This.text(2+($h*$cw); $height-3; String($h; "00"); 9; $t.muted; "")
		End if
	End for
	$s+=This.text(2; 10; "kWh by hour: line = recorded, bar = simulated"; 10; $t.muted; "")
	return This.picture($width; $height; $s)

// Half-hourly series with "now" marked: wholesale price or carbon intensity.
Function series($rows : Collection; $width : Integer; $height : Integer; $now : Integer; $caption : Text; $t : Object) : Picture
	If ($rows.length<2)
		return This.picture($width; $height; This.text(0; 16; $caption; 12; $t.ink; "font-weight=\"bold\"")+This.text(0; 36; "Nothing cached. Use Refresh energy data."; 12; $t.muted; ""))
	End if
	var $max : Real:=$rows.max("value")
	var $min : Real:=$rows.min("value")
	$min:=($min>0) ? 0 : $min
	var $span : Real:=($max=$min) ? 1 : ($max-$min)
	var $base : Real:=$height-16
	var $step : Real:=($width-36)/($rows.length-1)
	var $points : Collection:=[]
	var $s : Text:=This.text(0; 12; $caption; 12; $t.ink; "font-weight=\"bold\"")
	var $i : Integer
	For ($i; 0; $rows.length-1)
		var $x : Real:=36+($i*$step)
		$points.push(This.n($x)+","+This.n($base-((($base-26)*($rows[$i].value-$min))/$span)))
		If ((($rows[$i].atMin%720)=0))
			$s+=This.line($x; 22; $x; $base; $t.line; "")
		End if
		If ((($rows[$i].atMin%720)=0)) && ($x<($width-64))
			$s+=This.text($x+2; $height-3; cs.Clock.me.label($rows[$i].atMin); 9; $t.muted; "")
		End if
	End for
	$s+=This.text(32; 30; String(Round($max; 0)); 10; $t.muted; "text-anchor=\"end\"")+This.text(32; $base; String(Round($min; 0)); 10; $t.muted; "text-anchor=\"end\"")
	$s+="<polyline points=\""+$points.join(" ")+"\" fill=\"none\" stroke=\""+$t.accent+"\" stroke-width=\"2\"/>"
	If ($now>=$rows[0].atMin) && ($now<=$rows[($rows.length-1)].atMin)
		var $xn : Real:=36+((($now-$rows[0].atMin)/($rows[($rows.length-1)].atMin-$rows[0].atMin))*($width-36))
		$s+=This.line($xn; 22; $xn; $base; $t.bad; "stroke-width=\"1.5\"")
	End if
	return This.picture($width; $height; $s)

// ------------------------------------------------------------------ dispatch board
Function boardGeometry() : Object
	return {width: 876; left: 132; top: 26; lane: 58; from: 7; to: 20}

// Board x → minute of the day, to the half hour.
Function boardMinute($x : Real) : Integer
	var $g : Object:=This.boardGeometry()
	return Int((($g.from*60)+((($x-$g.left)/($g.width-$g.left))*(($g.to-$g.from)*60)))/30)*30

Function priorityColour($p : Integer; $t : Object) : Text
	return ($p=1) ? $t.bad : (($p=2) ? $t.warn : $t.busy)

Function board($day : Integer; $now : Integer; $selected : cs.WorkOrderEntity; $weather : Collection; $t : Object) : Picture
	var $g : Object:=This.boardGeometry()
	var $techs : cs.TechnicianSelection:=ds.Technician.query("active = :1"; True).orderBy("code")
	var $height : Integer:=$g.top+($techs.length*$g.lane)+2
	var $scale : Real:=($g.width-$g.left)/(($g.to-$g.from)*60)
	var $zero : Integer:=$day+($g.from*60)
	var $s : Text:=This.rect(0; 0; $g.width; $height; $t.card; "")
	var $w : Object
	For each ($w; $weather)
		If ($w.gustKmh>=60) || ($w.rainPct>=70)
			$s+=This.rect($g.left+(($w.hourMin-$zero)*$scale); 0; 60*$scale; $g.top-6; $t.warn; "fill-opacity=\""+(($w.gustKmh>=60) ? "0.55" : "0.25")+"\"")
		End if
	End for each
	var $lane : Integer:=0
	var $tech : cs.TechnicianEntity
	For each ($tech; $techs)
		var $y : Real:=$g.top+($lane*$g.lane)
		var $able : Boolean:=($selected=Null) || ($tech.skills.query("skillID = :1"; $selected.skillID).length>0)
		$s+=This.rect(0; $y; $g.width; $g.lane-2; $t.alt; "")
		$s+=This.rect($g.left+((($tech.shiftFromHour-$g.from)*60)*$scale); $y; (($tech.shiftToHour-$tech.shiftFromHour)*60)*$scale; $g.lane-2; $able ? $t.card : $t.alt; "stroke=\""+$t.line+"\" id=\"t_"+String($tech.ID)+"\"")
		$s+=This.text(8; $y+22; $tech.name; 12; $able ? $t.ink : $t.off; "font-weight=\"bold\"")
		$s+=This.text(8; $y+39; $tech.skills.skill.orderBy("code").extract("code").join(" · "); 10; $t.muted; "")
		$lane+=1
	End for each
	var $h : Integer
	For ($h; $g.from; $g.to-1)
		var $x : Real:=$g.left+((($h-$g.from)*60)*$scale)
		$s+=This.line($x; $g.top-6; $x; $height; $t.line; "stroke-dasharray=\"2 4\"")+This.text($x+3; 14; String($h; "00")+":00"; 10; $t.muted; "")
	End for
	$lane:=0
	For each ($tech; $techs)
		$y:=$g.top+($lane*$g.lane)
		var $job : cs.WorkOrderEntity
		For each ($job; cs.Dispatch.me.jobs($tech.ID; $day; $day+1440; 0))
			var $x1 : Real:=$g.left+(($job.plannedStartMin-$zero)*$scale)
			var $wide : Real:=($job.plannedEndMin-$job.plannedStartMin)*$scale
			var $id : Text:="id=\"w_"+String($job.ID)+"\" "
			var $sel : Boolean:=($selected#Null) && ($job.ID=$selected.ID)
			$s+=This.rect($x1+1; $y+6; $wide-2; $g.lane-14; ($job.status="Completed") ? $t.off : This.priorityColour($job.priority; $t); $id+"rx=\"6\""+($sel ? (" stroke=\""+$t.ink+"\" stroke-width=\"3\"") : ""))
			var $chars : Integer:=($wide-10)/6
			If ($chars>3)
				$s+=This.text($x1+7; $y+24; Substring($job.station.town; 1; $chars); 11; $t.onMark; $id+"font-weight=\"bold\"")
				$s+=This.text($x1+7; $y+39; Substring($job.status; 1; $chars); 10; $t.onMark; $id)
			End if
		End for each
		$lane+=1
	End for each
	If ($now>=$zero) && ($now<($day+($g.to*60)))
		var $xn : Real:=$g.left+(($now-$zero)*$scale)
		$s+=This.line($xn; $g.top-8; $xn; $height; $t.bad; "stroke-width=\"2\"")
	End if
	return This.picture($g.width; $height; $s)
