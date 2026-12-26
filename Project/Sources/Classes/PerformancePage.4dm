// Which stations earn, which stand idle, and when. Every mark leads to its sessions.
property stationID : Integer
property ddPeriod; ddMetric; row : Object
property rows; cells; points : Collection
property heatTitle; trendTitle; summary : Text
property heat; trend : Picture

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.stationID:=0

Function start()
	This.ddPeriod:=This.drop(This.periods(); This.prefs().period)
	This.ddMetric:=This.drop(["Highest revenue"; "Best energy margin"; "Most occupied"; "Least occupied"; "Lowest availability"; "Most energy"]; "Highest revenue")

Function load()
	var $w : Object:=This.window(This.choice(This.ddPeriod))
	var $all : Collection:=cs.Network.me.performance($w.from; $w.to)
	var $r : Object
	For each ($r; $all)
		$r.kWhText:=String(Round($r.kWh; 0); "###,##0")
		$r.occupied:=String(Round($r.utilisation*100; 1); "##0.0")+" %"
		$r.available:=String(Round($r.availability*100; 1); "##0.0")+" %"
		$r.revenueText:=cs.Money.me.whole($r.revenue)
	End for each
	var $order : Object:={}
	$order["Highest revenue"]:="revenue desc"
	$order["Best energy margin"]:="margin desc"
	$order["Most occupied"]:="utilisation desc"
	$order["Least occupied"]:="utilisation asc"
	$order["Lowest availability"]:="availability asc"
	$order["Most energy"]:="kWh desc"
	This.rows:=$all.orderBy(String($order[This.choice(This.ddMetric)]))
	This.select("lb_rank"; This.rows; "stationID"; This.stationID)
	This.loadCharts()

Function loadCharts()
	var $w : Object:=This.window(This.choice(This.ddPeriod))
	var $name : Text:="Whole network"
	var $r : Object
	If (This.stationID>0)
		$name:=ds.Station.get(This.stationID).name
		$r:=This.rows.find(Formula($1.value.stationID=$2); This.stationID)
		This.summary:=$name+": "+String($r.sessions)+" sessions, net revenue "+cs.Money.me.text($r.revenue)+", energy margin "+cs.Money.me.text($r.margin)+" at "+cs.Money.me.pence($r.cost)+" cost per kWh."
	Else
		This.summary:="Network: "+String(This.rows.sum("sessions"); "###,##0")+" sessions, "+String(Round(This.rows.sum("kWh"); 0); "###,##0")+" kWh, net revenue "+cs.Money.me.text(This.rows.sum("revenue"))+", energy margin "+cs.Money.me.text(This.rows.sum("margin"))+"."
	End if
	This.heatTitle:=$name+": % of connectors occupied · click an hour to see its sessions"
	This.trendTitle:=$name+": net revenue per "+(($w.step=1) ? "day" : "week")+" · click a bar to see its sessions"
	This.cells:=cs.Network.me.heatmap(This.stationID; $w.from; $w.to)
	This.heat:=cs.Svg.me.heatmap(This.cells; 568; 272; This.tokens())
	This.points:=cs.Network.me.trend(This.stationID; $w.from; $w.to; $w.step)
	var $bars : Collection:=[]
	For each ($r; This.points)
		$bars.push({value: $r.revenue; label: Substring(cs.Clock.me.label($r.fromMin); 1; Length(cs.Clock.me.label($r.fromMin))-6)})
	End for each
	This.trend:=cs.Svg.me.bars($bars; 568; 270; "£"; This.tokens())

// From an aggregate to the records behind it.
Function drillHour($cell : Integer)
	var $w : Object:=This.window(This.choice(This.ddPeriod))
	This.shell.sea.apply({kind: "Sessions"; stationID: This.stationID; fromMin: $w.from; toMin: $w.to; weekday: $cell\24; hour: $cell%24})
	This.shell.go(7)

Function drillBar($i : Integer)
	var $w : Object:=This.window(This.choice(This.ddPeriod))
	var $from : Integer:=This.points[$i].fromMin
	This.shell.sea.apply({kind: "Sessions"; stationID: This.stationID; fromMin: $from; toMin: $from+($w.step*1440)})
	This.shell.go(7)

Function clicked($name : Text)
	var $w : Object:=This.window(This.choice(This.ddPeriod))
	var $id : Text
	Case of
		: ($name="btn_allst")
			This.stationID:=0
			This.load()
		: ($name="pic_heat")
			$id:=SVG Find element ID by coordinates(*; "pic_heat"; MouseX; MouseY)
			If ($id="h_@")
				This.drillHour(Num(Substring($id; 3)))
			End if
		: ($name="pic_trend")
			$id:=SVG Find element ID by coordinates(*; "pic_trend"; MouseX; MouseY)
			If ($id="b_@")
				This.drillBar(Num(Substring($id; 3)))
			End if
		: ($name="btn_perfprev")
			cs.Documents.me.preview(cs.Documents.me.performanceReport($w.from; $w.to))
		: ($name="btn_perfpdf")
			This.savePDF(cs.Documents.me.performanceReport($w.from; $w.to); "Station performance.pdf")
	End case

Function changed($name : Text)
	This.load()

Function selected($name : Text)
	If (This.row#Null)
		This.stationID:=This.row.stationID
		This.loadCharts()
	End if

Function opened($name : Text)
	If (This.row#Null)
		This.shell.open(1; This.row.stationID)
	End if
