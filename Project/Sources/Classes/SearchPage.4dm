// One search over every kind of record, with saved and recent searches.
property q; count : Text
property ddKind; ddStatus; ddStation; ddSaved; ddHistory; row; cell : Object
property fromDate; toDate : Date
property minAmount; maxAmount : Real
property rows; stationIDs : Collection

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.q:=""
	This.fromDate:=!00-00-00!
	This.toDate:=!00-00-00!
	This.minAmount:=0
	This.maxAmount:=0
	This.cell:=Null

Function start()
	var $s : cs.StationSelection:=ds.Station.all().orderBy("name")
	This.stationIDs:=[0].combine($s.extract("ID"))
	This.ddStation:=This.drop(["Any station"].combine($s.extract("name")); "Any station")
	This.ddKind:=This.drop(cs.SearchService.me.kinds(); "Everything")
	This.ddStatus:=This.drop(["Any status"; "Active"; "Completed"; "Billed"; "Open"; "Scheduled"; "On site"; "Cancelled"; "Issued"; "Paid"; "Credited"; "Received"; "Approved"; "Disputed"; "Healthy"; "Reduced"; "Down"; "Expired"]; "Any status")
	This.loadLists()

Function loadLists()
	This.ddSaved:=This.drop(["—"].combine(This.prefs().savedSearches.extract("name")); "—")
	This.ddHistory:=This.drop(["—"].combine(This.prefs().history); "—")

Function load()
	This.run(False)

Function criteria() : Object
	var $status : Text:=This.choice(This.ddStatus)
	var $c : Object:={text: This.q; kind: This.choice(This.ddKind); status: ($status="Any status") ? "" : $status; stationID: This.stationIDs[This.ddStation.index]; fromMin: (This.fromDate=!00-00-00!) ? 0 : cs.Clock.me.at(This.fromDate; 0; 0); toMin: (This.toDate=!00-00-00!) ? 0 : cs.Clock.me.at(This.toDate+1; 0; 0); minAmount: This.minAmount; maxAmount: This.maxAmount}
	If (This.cell#Null)
		$c.weekday:=This.cell.weekday
		$c.hour:=This.cell.hour
	End if
	return $c

Function run($remember : Boolean)
	var $r : Object:=cs.SearchService.me.run(This.criteria())
	This.rows:=$r.rows
	var $days : Collection:=["Mon"; "Tue"; "Wed"; "Thu"; "Fri"; "Sat"; "Sun"]
	This.count:=String($r.total; "###,##0")+" record(s)"+(($r.total>$r.shown) ? (", the latest "+String($r.shown; "###,##0")+" shown") : "")+((This.cell=Null) ? "" : (" · occupied on "+$days[This.cell.weekday]+" between "+String(This.cell.hour; "00")+":00 and "+String(This.cell.hour+1; "00")+":00"))+" · double-click to open"
	If ($remember) && (This.q#"")
		cs.Prefs.me.remember("history"; This.q; 10)
		This.loadLists()
	End if

Function apply($c : Object)
	This.q:=($c.text=Null) ? "" : String($c.text)
	This.ddKind:=This.drop(This.ddKind.values; String($c.kind))
	This.ddStatus:=This.drop(This.ddStatus.values; (($c.status=Null) || ($c.status="")) ? "Any status" : $c.status)
	var $i : Integer:=This.stationIDs.indexOf(Num($c.stationID))
	This.ddStation:=This.drop(This.ddStation.values; This.ddStation.values[(($i<0) ? 0 : $i)])
	This.fromDate:=(Num($c.fromMin)>0) ? cs.Clock.me.day($c.fromMin) : !00-00-00!
	This.toDate:=(Num($c.toMin)>0) ? cs.Clock.me.day($c.toMin-1) : !00-00-00!
	This.minAmount:=Num($c.minAmount)
	This.maxAmount:=Num($c.maxAmount)
	This.cell:=($c.weekday=Null) ? Null : {weekday: $c.weekday; hour: $c.hour}
	This.run(False)

Function clicked($name : Text)
	Case of
		: ($name="btn_find")
			This.run(True)
		: ($name="btn_clear")
			This.apply({kind: "Everything"})
		: ($name="btn_save")
			var $title : Text:=Request("Name this search:"; This.q; "Save"; "Cancel")
			If (OK=1) && ($title#"")
				var $list : Collection:=This.prefs().savedSearches.filter(Formula($1.value.name#$2); $title)
				$list.push({name: $title; criteria: This.criteria()})
				cs.Prefs.me.set("savedSearches"; $list)
				This.loadLists()
			End if
		: ($name="btn_unsave") && (This.ddSaved.index>0)
			var $gone : Text:=This.choice(This.ddSaved)
			cs.Prefs.me.set("savedSearches"; This.prefs().savedSearches.filter(Formula($1.value.name#$2); $gone))
			This.loadLists()
		: ($name="btn_csv")
			var $file : Text:=Select document("ChargePoint search.csv"; ".csv"; "Export results"; File name entry)
			If (OK=1)
				File(DOCUMENT; fk platform path).setText(cs.SearchService.me.csv(This.rows))
				This.count:="Exported "+String(This.rows.length)+" record(s)."
			End if
	End case

Function changed($name : Text)
	Case of
		: ($name="dd_saved")
			If (This.ddSaved.index>0)
				This.apply(This.prefs().savedSearches[(This.ddSaved.index-1)].criteria)
			End if
		: ($name="dd_hist")
			If (This.ddHistory.index>0)
				This.q:=This.choice(This.ddHistory)
				This.run(False)
			End if
		Else
			This.run($name="in_q")
	End case

Function opened($name : Text)
	If (This.row=Null)
		return
	End if
	If (This.row.kind="Customer")
		This.apply({kind: "Invoices"; text: ds.Customer.get(This.row.customerID).name})
	Else
		This.shell.open(This.row.page; This.row.id)
	End if
