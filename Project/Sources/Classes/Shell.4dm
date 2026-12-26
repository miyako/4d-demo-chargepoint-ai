// The application window: navigation, theme, global search and the guided tour. Each page has its own controller.
property user; logo; title; crumb; strip; globalText : Text
property page; tourStep : Integer
property net; perf; tar; dis; bil; ene; sea; set; capture : Object

Class constructor()
	This.user:=Current system user
	This.logo:="⌁"
	This.page:=1
	This.tourStep:=-1
	This.build()

Function build()
	This.net:=cs.NetworkPage.new(This)
	This.perf:=cs.PerformancePage.new(This)
	This.tar:=cs.TariffPage.new(This)
	This.dis:=cs.DispatchPage.new(This)
	This.bil:=cs.BillingPage.new(This)
	This.ene:=cs.EnergyPage.new(This)
	This.sea:=cs.SearchPage.new(This)
	This.set:=cs.SettingsPage.new(This)

Function titles() : Collection
	return ["Network"; "Performance"; "Tariffs"; "Dispatch"; "Billing"; "Energy"; "Search"; "Settings"]

Function controller() : Object
	return [This.net; This.perf; This.tar; This.dis; This.bil; This.ene; This.sea; This.set][(This.page-1)]

Function begin()
	var $c : Object
	For each ($c; [This.net; This.perf; This.tar; This.dis; This.bil; This.ene; This.sea])
		$c.start()
	End for each

// After a demonstration reset every remembered record is gone.
Function restart()
	This.build()
	This.begin()
	This.go(1)

Function onFormEvent($event : Object)
	var $name : Text:=String($event.objectName)
	Case of
		: ($event.code=On Load)
			This.begin()
			This.tour(-1)
			This.go(Num(cs.Prefs.me.data().landingPage))
			If (This.capture#Null)
				SET TIMER(40)
			End if
		: ($event.code=On Timer)
			SET TIMER(0)
			This.capture.next(This)
		: ($event.code=On Close Box)
			CANCEL
		: ($event.code=On Clicked)
			This.clicked($name)
		: ($event.code=On Data Change)
			If ($name="in_global")
				This.findGlobal()
			Else
				This.controller().changed($name)
			End if
		: ($event.code=On Selection Change)
			This.controller().selected($name)
		: ($event.code=On Double Clicked)
			This.controller().opened($name)
	End case

Function clicked($name : Text)
	Case of
		: ($name="nav_@")
			This.go(Num(Substring($name; 5)))
		: ($name="btn_global")
			This.findGlobal()
		: ($name="btn_tour")
			This.tour(0)
		: ($name="btn_tournext")
			This.tour(This.tourStep+1)
		: ($name="btn_tourback")
			This.tour((This.tourStep>0) ? (This.tourStep-1) : 0)
		: ($name="btn_tourend")
			This.tour(-1)
		: ($name="btn_tourdo")
			cs.Tour.me.act(This; This.tourStep)
		Else
			This.controller().clicked($name)
	End case

Function go($page : Integer)
	This.page:=(($page<1) || ($page>8)) ? 1 : $page
	FORM GOTO PAGE(This.page)
	This.title:=This.titles()[(This.page-1)]
	This.crumb:=cs.Clock.me.dayLabel(cs.Clock.me.now())+", "+cs.Clock.me.hhmm(cs.Clock.me.now())+" UK time · "+cs.Prefs.me.data().operatorName
	This.controller().load()
	This.applyTheme()

// Opens a record where it is worked on.
Function open($page : Integer; $id : Integer)
	Case of
		: ($page=1)
			This.net.stationID:=$id
		: ($page=4)
			This.dis.choose($id)
		: ($page=5) && ($id>0)
			This.bil.invoiceID:=$id
			This.bil.ddStatus:=This.bil.drop(This.bil.ddStatus.values; "All documents")
		: ($page=6)
			This.ene.purchaseID:=$id
			var $p : cs.EnergyPurchaseEntity:=ds.EnergyPurchase.get($id)
			This.ene.ddMonth:=This.ene.drop(This.ene.ddMonth.values; cs.Clock.me.monthLabel($p.periodFromMin))
	End case
	This.go($page)

Function findGlobal()
	If (This.globalText#"")
		This.sea.apply({text: This.globalText; kind: "Everything"})
		This.sea.run(True)
		This.go(7)
	End if

Function tokens() : Object
	var $p : Object:=cs.Prefs.me.data()
	return cs.Theme.me.tokens($p.theme; $p.accent; cs.Theme.me.isDark($p.appearance; FORM Get color scheme))

// Object names carry a role prefix; this is the only place where screen colours are applied.
Function applyTheme()
	var $p : Object:=cs.Prefs.me.data()
	SET APPLICATION COLOR SCHEME(($p.appearance="System") ? "inherited" : Lowercase($p.appearance))
	var $t : Object:=This.tokens()
	ARRAY TEXT($names; 0)
	FORM GET OBJECTS($names)
	var $i : Integer
	For ($i; 1; Size of array($names))
		var $n : Text:=$names{$i}
		var $prefix : Text:=Substring($n; 1; Position("_"; $n))
		Case of
			: ($n="bg_page")
				OBJECT SET RGB COLORS(*; $n; $t.page; $t.page)
			: ($prefix="rail_")
				OBJECT SET RGB COLORS(*; $n; $t.rail; $t.rail)
			: ($prefix="rx_")
				OBJECT SET RGB COLORS(*; $n; $t.railText; "transparent")
			: ($prefix="navon_")
				OBJECT SET RGB COLORS(*; $n; $t.accent; $t.accent)
				OBJECT SET VISIBLE(*; $n; $n=("navon_"+String(This.page)))
			: ($prefix="card_")
				OBJECT SET RGB COLORS(*; $n; $t.line; $t.card)
			: ($prefix="tx_") || ($prefix="cb_")
				OBJECT SET RGB COLORS(*; $n; $t.ink; "transparent")
			: ($prefix="mu_")
				OBJECT SET RGB COLORS(*; $n; $t.muted; "transparent")
			: ($prefix="ac_")
				OBJECT SET RGB COLORS(*; $n; $t.accent; "transparent")
			: ($prefix="lb_") && (Position("_c"; $n; 4)=0) && (Position("_h"; $n; 4)=0)
				OBJECT SET RGB COLORS(*; $n; $t.ink; $t.card; $t.alt)
				LISTBOX SET ROWS HEIGHT(*; $n; ($p.density="Compact") ? 20 : 25; lk pixels)
		End case
	End for

Function tour($step : Integer)
	var $steps : Collection:=cs.Tour.me.steps()
	This.tourStep:=(($step<0) || ($step>=$steps.length)) ? -1 : $step
	var $on : Boolean:=(This.tourStep>=0)
	var $n : Text
	For each ($n; ["btn_tourback"; "btn_tourdo"; "btn_tournext"; "btn_tourend"])
		OBJECT SET VISIBLE(*; $n; $on)
	End for each
	If (Not($on))
		This.strip:="Click a station to inspect it. ⌘1–⌘8 switch workspace. Guided tour follows one fault, one tariff and one month-end from start to finish."
		return
	End if
	var $s : Object:=$steps[This.tourStep]
	This.strip:=String(This.tourStep+1)+" of "+String($steps.length)+" · "+$s.title+"\n"+$s.text
	OBJECT SET VISIBLE(*; "btn_tourdo"; $s.act#"")
	OBJECT SET TITLE(*; "btn_tourdo"; $s.act)
	cs.Tour.me.enter(This; This.tourStep)
