// Development tool: walks the running window through its workspaces, writes a screenshot of each, and
// posts real mouse clicks to check that the form reacts to them. Not used by the application.
property folder : 4D.Folder
property step : Integer
property shots; clicks : Collection

Class constructor($folder : 4D.Folder)
	This.folder:=$folder
	This.step:=-1
	This.clicks:=[]

// Each entry prepares one view; the picture is taken on the next timer tick, after the redraw.
Function names() : Collection
	return ["network"; "network-public"; "performance"; "tariffs"; "dispatch"; "billing"; "energy"; "search"; "settings"; "tour"; "network-dark"; "dispatch-dark"; "performance-harbour"; "tariffs-moorland"; "click-nav"; "click-map"; "click-list"; "key-page"; "reset-tour"; "end"]

Function next($s : cs.Shell)
	var $names : Collection:=This.names()
	If (This.step>=0)
		This.finish($s; $names[This.step])
	End if
	This.step+=1
	If ($names[This.step]="end")
		File("/PACKAGE/Evidence/gui-clicks.json").setText(JSON Stringify(This.clicks; *))
		CANCEL
		return
	End if
	This.prepare($s; $names[This.step])
	SET TIMER(60)

Function finish($s : cs.Shell; $name : Text)
	Case of
		: ($name="click-nav")
			This.clicks.push({action: "Click on the Energy button of the rail"; passed: ($s.page=6); result: "page "+String($s.page)})
		: ($name="click-map")
			This.clicks.push({action: "Click on Exeter Gateway on the map"; passed: ($s.net.name="Exeter Gateway"); result: $s.net.name})
		: ($name="click-list")
			This.clicks.push({action: "Click on the second tariff plan"; passed: ($s.tar.planID=$s.tar.plans[1].id); result: String($s.tar.planID)})
		: ($name="key-page")
			This.clicks.push({action: "⌘4 on the keyboard"; passed: ($s.page=4); result: "page "+String($s.page)})
		: ($name="reset-tour")
			This.tourResult($s)
		Else
			var $picture : Picture
			FORM SCREENSHOT($picture)
			WRITE PICTURE FILE(This.folder.file($name+".png").platformPath; $picture; ".png")
	End case

Function look($appearance : Text; $theme : Text)
	cs.Prefs.me.set("appearance"; $appearance)
	cs.Prefs.me.set("theme"; $theme)

// Posts a click at window coordinates of this process.
Function click($x : Integer; $y : Integer)
	POST CLICK($x; $y; Current process)

Function station($code : Text) : Integer
	return ds.Station.query("code = :1"; $code).first().ID

Function prepare($s : cs.Shell; $name : Text)
	Case of
		: ($name="network")
			$s.net.stationID:=This.station("BOD")
			$s.go(1)
		: ($name="network-public")
			$s.net.showPublic:=True
			$s.net.choose(This.station("PLY"))
			$s.net.zoom(3.2)
		: ($name="performance")
			$s.go(2)
		: ($name="tariffs")
			$s.go(3)
			cs.Tour.me.reprice($s)
		: ($name="dispatch")
			$s.dis.choose(cs.Tour.me.order().ID)
			$s.go(4)
			$s.dis.best()
		: ($name="billing")
			$s.go(5)
		: ($name="energy")
			$s.go(6)
		: ($name="search")
			$s.sea.apply({kind: "Sessions"; text: "Blue Door"; status: "Completed"; minAmount: 10})
			$s.go(7)
		: ($name="settings")
			$s.go(8)
		: ($name="tour")
			$s.tour(6)
			cs.Tour.me.act($s; 6)
		: ($name="network-dark")
			$s.tour(-1)
			This.look("Dark"; "Tideline")
			$s.net.showPublic:=False
			$s.net.fit()
			$s.net.stationID:=This.station("EXE")
			$s.go(1)
		: ($name="dispatch-dark")
			$s.go(4)
		: ($name="performance-harbour")
			This.look("Dark"; "Harbour night")
			$s.perf.stationID:=This.station("PLY")
			$s.go(2)
		: ($name="tariffs-moorland")
			This.look("Light"; "Moorland")
			$s.go(3)
		: ($name="click-nav")
			This.look("Light"; "Tideline")
			$s.go(1)
			This.click(42; 58+(5*74)+30)
		: ($name="click-map")
			$s.net.stationID:=0
			$s.net.fit()
			$s.go(1)
			var $e : cs.StationEntity:=ds.Station.get(This.station("EXE"))
			This.click(84+cs.Svg.me.mapX($s.net.view; $e.lon); 52+cs.Svg.me.mapY($s.net.view; $e.lat))
		: ($name="click-list")
			$s.go(3)
			This.click(150; 60+22+25+12)
		: ($name="key-page")
			$s.go(1)
			POST KEY(Character code("4"); Command key mask; Current process)
		: ($name="reset-tour")
			This.runTour($s)
	End case

// Rebuilds the demonstration data, then takes every tour step with its "Do it for me" action.
Function runTour($s : cs.Shell)
	var $reset : Object:=cs.Seeder.new(cs.Clock.me.now()).reset()
	This.clicks.push({action: "Reset demonstration data"; passed: $reset.success; result: String(ds.ChargingSession.all().length)+" sessions"})
	$s.restart()
	var $i : Integer
	For ($i; 0; cs.Tour.me.steps().length-1)
		$s.tour($i)
		cs.Tour.me.act($s; $i)
	End for

Function tourResult($s : cs.Shell)
	var $from : Integer:=cs.Clock.me.monthStart(cs.Clock.me.now(); -1)
	var $bod : cs.ConnectorEntity:=ds.Connector.query("code = :1"; "BOD-1A").first()
	var $draft : cs.TariffVersionEntity:=ds.TariffVersion.query("plan.code = :1 and status = :2"; "RAPID"; "Draft").first()
	This.clicks.push({action: "Tour: charger repaired and back in service"; passed: ($bod.status="Available") && (cs.Tour.me.order().status="Completed"); result: $bod.status})
	This.clicks.push({action: "Tour: draft tariff with a 69p peak"; passed: ($draft#Null) && ($draft.bands.query("label = :1"; "Peak").first().pricePerKWh=0.69); result: ($draft=Null) ? "none" : ("version "+String($draft.version))})
	This.clicks.push({action: "Tour: Launceston bill disputed"; passed: ds.EnergyPurchase.query("status = :1 and station.code = :2"; "Disputed"; "LAU").length=1; result: ""})
	// Every Kestrel session is invoiced except those whose own readings still need a decision.
	var $to : Integer:=cs.Clock.me.monthStart(cs.Clock.me.now(); 0)
	var $billed : Integer:=ds.InvoiceSession.query("invoice.customer.name = :1 and invoice.periodFromMin = :2"; "Kestrel@"; $from).length
	var $all : Integer:=ds.ChargingSession.query("customer.name = :1 and startMin >= :2 and startMin < :3"; "Kestrel@"; $from; $to).length
	var $left : Collection:=cs.Billing.me.exceptions($from; $to).query("customer = :1"; "Kestrel@")
	var $n : Integer:=ds.Invoice.query("periodFromMin = :1"; $from).length
	This.clicks.push({action: "Tour: month closed, released sessions invoiced"; passed: ($n=16) && ($billed=($all-$left.length)) && (cs.Tour.me.lapsed($left)=Null); result: String($n)+" invoices, "+String($billed)+" of "+String($all)+" Kestrel sessions, "+String($left.length)+" still held for their readings"})
