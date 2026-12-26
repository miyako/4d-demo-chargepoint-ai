// Personal preferences (kept outside the business data), external feeds and the demonstration reset.
property ddAppearance; ddTheme; ddAccent; ddDensity; ddLanding; ddLayer; ddPeriod; feed; operatorItem : Object
property operator; note; demo; feedNote; feedMessage : Text
property feeds; operators : Collection

Class extends Page

Class constructor($shell : Object)
	Super($shell)

Function load()
	var $p : Object:=This.prefs()
	This.ddAppearance:=This.drop(["System"; "Light"; "Dark"]; $p.appearance)
	This.ddTheme:=This.drop(cs.Theme.me.names(); $p.theme)
	This.ddAccent:=This.drop(cs.Theme.me.accents(); $p.accent)
	This.ddDensity:=This.drop(["Comfortable"; "Compact"]; $p.density)
	This.ddLanding:=This.drop(This.shell.titles(); This.shell.titles()[(Num($p.landingPage)-1)])
	This.ddLayer:=This.drop(This.shell.net.layers(); $p.mapLayer)
	This.ddPeriod:=This.drop(This.periods(); $p.period)
	This.operator:=$p.operatorName
	This.note:="The operator name appears on printed documents, which keep their own colours whatever the theme."
	This.demo:=String(ds.Station.all().length)+" stations, "+String(ds.Connector.all().length)+" connectors, "+String(ds.ChargingSession.all().length; "###,##0")+" sessions, "+String(ds.Invoice.all().length)+" invoices.\n\nReset deletes every business record, including anything you entered, and builds the synthetic network again around the current time. Stored external data and preferences stay."
	This.feedNote:="Stored copies are used until you refresh them. Nothing in billing, tariffs or dispatch depends on these services."
	var $rows : Collection:=[]
	var $f : Object
	For each ($f; [{name: "Wholesale price, Elexon"; class: "MarketPrice"; use: "Energy: price range and purchase timing"}; {name: "Carbon intensity, NESO"; class: "CarbonSlot"; use: "Energy: cleanest charging window"}; {name: "Weather, Open-Meteo"; class: "WeatherHour"; use: "Dispatch: wind and rain on the day board"}; {name: "Chargers, OpenStreetMap"; class: "PublicCharger"; use: "Network map and the list below"}])
		var $any : 4D.Entity:=ds[$f.class].all().first()
		$rows.push({name: $f.name; rows: ds[$f.class].all().length; at: ($any=Null) ? "never" : Replace string(Substring($any.retrievedAt; 1; 16); "T"; " "); use: $f.use})
	End for each
	This.feeds:=$rows
	This.loadOperators()

Function loadOperators()
	var $stations : Collection:=ds.Station.all().toCollection("lat,lon")
	var $by : Object:={}
	var $rows : Collection:=[]
	var $c : Object
	For each ($c; ds.PublicCharger.all().toCollection("operator,lat,lon"))
		var $name : Text:=($c.operator="") ? "Operator not mapped" : $c.operator
		If ($by[$name]=Null)
			$by[$name]:={operator: $name; sites: 0; near: 0}
			$rows.push($by[$name])
		End if
		$by[$name].sites+=1
		var $close : Boolean:=False
		var $s : Object
		For each ($s; $stations) Until ($close)
			// A degree of latitude is 111 km: skip the exact distance for far pairs.
			If (Abs($s.lat-$c.lat)<0.05)
				$close:=(cs.Geo.me.km($s.lat; $s.lon; $c.lat; $c.lon)<=5)
			End if
		End for each
		$by[$name].near+=$close ? 1 : 0
	End for each
	This.operators:=$rows.orderBy("sites desc, operator asc")

Function savePreferences()
	var $v : Object:={appearance: This.choice(This.ddAppearance); theme: This.choice(This.ddTheme); accent: This.choice(This.ddAccent); density: This.choice(This.ddDensity); landingPage: This.ddLanding.index+1; mapLayer: This.choice(This.ddLayer); period: This.choice(This.ddPeriod); operatorName: This.operator}
	var $key : Text
	For each ($key; $v)
		cs.Prefs.me.set($key; $v[$key])
	End for each
	This.shell.net.start()
	This.shell.perf.start()
	This.shell.applyTheme()

Function clicked($name : Text)
	var $r : Object
	Case of
		: ($name="btn_feed@")
			Case of
				: ($name="btn_feed1")
					$r:=cs.Feeds.me.refreshMarket(This.now())
				: ($name="btn_feed2")
					$r:=cs.Feeds.me.refreshCarbon(This.now())
				: ($name="btn_feed3")
					$r:=cs.Feeds.me.refreshWeather()
				Else
					$r:=cs.Feeds.me.refreshChargers()
			End case
			This.load()
			This.feedMessage:=$r.success ? (String($r.count)+" rows stored.") : ("Not updated, the stored copy is kept. "+$r.message)
		: ($name="btn_reset")
			// A typed word, because a stray Return must not be able to delete everything.
			var $ask : cs.Ask:=cs.Ask.new("Reset demonstration data"; "Deletes every business record, including anything you entered, and builds the synthetic network again."; [{label: "Type RESET"; text: ""}])
			If ($ask.show())
				If (Uppercase($ask.answer(0))="RESET")
					$r:=cs.Seeder.new(This.now()).reset()
					If (Not($r.success))
						ALERT($r.message)
					End if
					This.shell.restart()
				Else
					This.feedMessage:="Nothing was deleted: the word RESET was not typed."
				End if
			End if
	End case

Function changed($name : Text)
	This.savePreferences()
