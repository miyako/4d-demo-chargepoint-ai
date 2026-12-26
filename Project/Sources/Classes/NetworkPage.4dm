// The map-first control room: where every station is, how it is doing, and what to do next.
property stationID : Integer
property view; ddLayer; connector; attentionItem : Object
property showPublic; showLabels : Boolean
property k1; k2; k3; k4; legend; name; sub : Text
property connectors; attention : Collection
property map; day : Picture

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.stationID:=0
	This.fit()

Function fit()
	This.view:={width: 880; height: 696; zoom: 1; cx: 500; cy: 373}

Function layers() : Collection
	return ["Status"; "Revenue, 30 days"; "Occupancy, 30 days"; "Energy margin, 30 days"]

Function start()
	var $p : Object:=This.prefs()
	This.ddLayer:=This.drop(This.layers(); $p.mapLayer)
	This.showPublic:=$p.showPublic
	This.showLabels:=$p.showLabels

Function load()
	var $t : Object:=cs.Network.me.tiles(This.now())
	This.k1:=String($t.usable)+" of "+String($t.connectors)
	This.k2:=String($t.charging)
	This.k3:=cs.Money.me.whole($t.revenue7)
	This.k4:=String($t.openOrders)
	This.attention:=cs.Network.me.attention(This.now())
	This.drawMap()
	This.loadStation()

Function stationRows() : Collection
	var $layer : Text:=This.choice(This.ddLayer)
	var $values : Object:={}
	If ($layer#"Status")
		var $w : Object:=This.window("Last 30 days")
		var $key : Text:=($layer="Revenue@") ? "revenue" : (($layer="Occupancy@") ? "utilisation" : "margin")
		var $row : Object
		For each ($row; cs.Network.me.performance($w.from; $w.to))
			$values[String($row.stationID)]:=($row[$key]>0) ? $row[$key] : 0
		End for each
	End if
	// Connector states are read once and grouped, not queried per station.
	var $state : Object:={}
	var $c : Object
	For each ($c; ds.Connector.all().toCollection("status,charger.stationID"))
		var $id : Text:=String($c.charger.stationID)
		If ($state[$id]=Null)
			$state[$id]:={all: 0; free: 0; down: 0}
		End if
		$state[$id].all+=1
		$state[$id].free+=($c.status="Available") ? 1 : 0
		$state[$id].down+=(($c.status="Faulted") || ($c.status="Offline")) ? 1 : 0
	End for each
	var $rows : Collection:=[]
	var $s : Object
	For each ($s; ds.Station.all().toCollection("ID,name,lat,lon,siteType"))
		$id:=String($s.ID)
		var $n : Object:=$state[$id]
		$rows.push({id: $s.ID; name: $s.name; lat: $s.lat; lon: $s.lon; major: ($s.siteType="Hub"); free: $n.free; health: ($n.down=0) ? "Healthy" : (($n.down=$n.all) ? "Down" : "Reduced"); value: Num($values[$id])})
	End for each
	return $rows

Function drawMap()
	var $layer : Text:=This.choice(This.ddLayer)
	This.legend:=($layer="Status") ? "Number = free connectors.  Green all usable, amber some out, red all out" : "Circle area shows the amount.  Click a station for detail"
	var $public : Collection:=This.showPublic ? ds.PublicCharger.all().toCollection("lat,lon") : []
	If (This.showPublic) && ($public.length=0)
		This.message:="No public charger data is stored yet. Fetch it in Settings."
	End if
	This.map:=cs.Svg.me.map(This.view; This.stationRows(); $layer; This.stationID; $public; This.showLabels; This.tokens())

Function station() : cs.StationEntity
	return (This.stationID>0) ? ds.Station.get(This.stationID) : Null

Function choose($id : Integer)
	This.stationID:=$id
	This.message:=""
	var $s : cs.StationEntity:=This.station()
	If ($s#Null) && (This.view.zoom>1)
		This.view.cx:=cs.Geo.me.x($s.lon)
		This.view.cy:=cs.Geo.me.y($s.lat)
	End if
	This.drawMap()
	This.loadStation()

Function loadStation()
	var $s : cs.StationEntity:=This.station()
	var $names : Collection:=["btn_start"; "btn_stop"; "btn_fault"; "btn_off"; "btn_on"; "btn_toperf"]
	var $n : Text
	For each ($n; $names)
		OBJECT SET ENABLED(*; $n; $s#Null)
	End for each
	If ($s=Null)
		This.name:="Choose a station"
		This.sub:="Click a circle on the map, or a line under Needs attention."
		This.connectors:=[]
		This.day:=cs.Svg.me.picture(10; 10; "")
		return
	End if
	var $v : cs.TariffVersionEntity:=cs.TariffService.me.versionAt($s.planID; This.now())
	var $cell : Object:=cs.Rating.me.grid($v.ID)[cs.Clock.me.dayKind(This.now())][cs.Clock.me.hour(This.now())]
	This.name:=$s.name
	This.sub:=$s.siteType+" in "+$s.town+" · hosted by "+$s.hostName+"\n"+$s.plan.name+" tariff, "+cs.Money.me.pence($cell.price)+" now ("+Lowercase($cell.label)+") · grid limit "+String($s.gridKW)+" kW"
	var $rows : Collection:=[]
	var $c : cs.ConnectorEntity
	For each ($c; ds.Connector.query("charger.stationID = :1"; $s.ID).orderBy("code"))
		$rows.push({id: $c.ID; code: $c.code; plug: $c.plug+" "+String($c.powerKW)+" kW"; status: $c.status; since: cs.Clock.me.label($c.statusSinceMin)})
	End for each
	This.connectors:=$rows
	var $w : Object:=This.window("Last 30 days")
	var $heat : Collection:=cs.Network.me.heatmap($s.ID; $w.from; $w.to)
	var $bars : Collection:=[]
	var $h; $d : Integer
	For ($h; 0; 23)
		var $sum : Real:=0
		For ($d; 0; 6)
			$sum+=$heat[(($d*24)+$h)]
		End for
		$bars.push({value: ($sum/7)*100; label: String($h; "00"); mark: ($h=cs.Clock.me.hour(This.now()))})
	End for
	This.day:=cs.Svg.me.bars($bars; 356; 74; "% occupied by hour, 30 days"; This.tokens())

Function mapClick()
	var $id : Text:=SVG Find element ID by coordinates(*; "pic_map"; MouseX; MouseY)
	Case of
		: ($id="s_@")
			This.choose(Num(Substring($id; 3)))
		: (This.view.zoom>1)
			// A click beside the stations moves the map there.
			This.view.cx:=This.view.cx+((MouseX-(This.view.width/2))/cs.Svg.me.mapScale(This.view))
			This.view.cy:=This.view.cy+((MouseY-(This.view.height/2))/cs.Svg.me.mapScale(This.view))
			This.drawMap()
	End case

Function zoom($factor : Real)
	var $z : Real:=This.view.zoom*$factor
	If ($z<1.05)
		This.fit()
	Else
		var $s : cs.StationEntity:=This.station()
		If (This.view.zoom=1) && ($s#Null)
			This.view.cx:=cs.Geo.me.x($s.lon)
			This.view.cy:=cs.Geo.me.y($s.lat)
		End if
		This.view.zoom:=($z>12) ? 12 : $z
	End if
	This.drawMap()

Function current() : cs.ConnectorEntity
	return (This.connector=Null) ? Null : ds.Connector.get(This.connector.id)

Function after($result : Object; $done : Text)
	This.load()
	This.report($result; $done)

Function startSession()
	var $c : cs.ConnectorEntity:=This.current()
	var $people : cs.CustomerSelection:=ds.Customer.all().orderBy("code")
	var $ask : cs.Ask:=cs.Ask.new("Start a session on "+$c.code; "The price in force now applies to the whole session."; [{label: "Customer"; values: $people.extract("name")}])
	If ($ask.show())
		This.after(cs.SessionService.me.start($c; $people[$ask.index(0)]; "Control room"; This.now(); This.actor()); "Session started on "+$c.code+".")
	End if

Function stopSession()
	var $c : cs.ConnectorEntity:=This.current()
	var $s : cs.ChargingSessionEntity:=$c.activeSession()
	If ($s=Null)
		This.message:=$c.code+" has no session in progress."
		return
	End if
	var $minutes : Integer:=This.now()-$s.startMin
	$minutes:=($minutes<1) ? 1 : $minutes
	var $guess : Real:=Round((($c.powerKW*0.6)*$minutes)/60; 1)
	var $ask : cs.Ask:=cs.Ask.new("End "+$s.number; $s.customer.name+", started "+cs.Clock.me.label($s.startMin)+". Enter the energy shown on the charger."; [{label: "Energy, kWh"; text: String(($guess>70) ? 70 : $guess)}])
	If ($ask.show())
		var $r : Object:=cs.SessionService.me.stop($s; Num($ask.answer(0)); $s.startMin+$minutes; $s.startMin+$minutes; This.actor())
		This.after($r; "Session ended, "+cs.Money.me.text(Num($r.netAmount))+" net.")
	End if

Function reportFault()
	var $c : cs.ConnectorEntity:=This.current()
	var $codes : Collection:=["E101 No contact with back office"; "E104 Payment terminal"; "E203 Rectifier over-temperature"; "E302 Cable or retractor"; "E305 Connector latch"; "E401 Residual-current device"]
	var $ask : cs.Ask:=cs.Ask.new("Report a fault on "+$c.code; "The connector goes out of use and a work order is raised."; [{label: "Fault"; values: $codes}; {label: "Severity"; values: ["Minor"; "Major"; "Critical"]}; {label: "Description"; text: ""}])
	If ($ask.show())
		This.after(cs.Dispatch.me.reportFault($c; Substring($ask.answer(0); 1; 4); $ask.answer(1); ($ask.answer(2)="") ? Substring($ask.answer(0); 6) : $ask.answer(2); "Control room"; This.now(); This.actor()); "Fault recorded and work order raised. Plan the visit in Dispatch.")
	End if

Function clicked($name : Text)
	Case of
		: ($name="pic_map")
			This.mapClick()
		: ($name="btn_zin")
			This.zoom(1.6)
		: ($name="btn_zout")
			This.zoom(0.625)
		: ($name="btn_zfit")
			This.fit()
			This.drawMap()
		: ($name="cb_@")
			cs.Prefs.me.set("showPublic"; This.showPublic)
			cs.Prefs.me.set("showLabels"; This.showLabels)
			This.drawMap()
		: ($name="btn_toperf")
			This.shell.perf.stationID:=This.stationID
			This.shell.go(2)
		: (This.current()=Null) && (["btn_start"; "btn_stop"; "btn_fault"; "btn_off"; "btn_on"].indexOf($name)>=0)
			This.message:="Select a connector in the list first."
		: ($name="btn_start")
			This.startSession()
		: ($name="btn_stop")
			This.stopSession()
		: ($name="btn_fault")
			This.reportFault()
		: ($name="btn_off")
			var $reason : Text:=Request("Why is "+This.current().code+" going offline?"; ""; "Take offline"; "Cancel")
			If (OK=1)
				This.after(cs.Network.me.withdraw(This.current(); $reason; This.now(); This.actor()); "Taken offline.")
			End if
		: ($name="btn_on")
			This.after(cs.Network.me.restore(This.current(); This.now(); This.actor()); "Back in service.")
	End case

Function changed($name : Text)
	If ($name="dd_layer")
		cs.Prefs.me.set("mapLayer"; This.choice(This.ddLayer))
		This.drawMap()
	End if

Function opened($name : Text)
	If ($name="lb_att") && (This.attentionItem#Null)
		This.shell.open(This.attentionItem.page; This.attentionItem.id)
	End if
