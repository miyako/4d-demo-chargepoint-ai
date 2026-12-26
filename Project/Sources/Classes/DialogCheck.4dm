// Development tool: works the running window like a user. It clicks a real button or list row, a second
// process answers the dialog from the keyboard, and the stored data is checked. Not used by the application.
property steps; results : Collection
property step; tries : Integer
property kept : Variant
property slot : Object

Class constructor()
	This.step:=-1
	This.tries:=1
	This.results:=[]
	This.steps:=This.plan()

// name; page; prepare; click: button name, or list and row (dbl: double-click); keys: the answer; check
Function plan() : Collection
	var $o : Collection:=[]
	$o.push({name: "Select a connector in the list"; ready: Formula($1.net.choose(ds.Station.query("code = :1"; "PLY").first().ID)); page: 1; list: "lb_con"; row: Formula($1.net.connectors.extract("status").indexOf("Available")+1); check: Formula($1.net.connector.status="Available")})
	$o.push({name: "Start session: Escape cancels"; click: "btn_start"; keys: ["esc"]; note: Formula(ds.ChargingSession.query("status = :1"; "Active").length); check: Formula(ds.ChargingSession.query("status = :1"; "Active").length=$2)})
	$o.push({name: "Start session: Return accepts"; click: "btn_start"; keys: ["return"]; note: Formula($1.net.connector.id); check: Formula(ds.Connector.get($2).status="Charging")})
	$o.push({name: "Reselect the charging connector"; list: "lb_con"; row: Formula($1.net.connectors.extract("id").indexOf($1.capture.kept)+1); check: Formula($1.net.connector.status="Charging")})
	$o.push({name: "End session: typed energy is stored"; click: "btn_stop"; keys: ["all"; "0.5"; "return"]; note: Formula($1.net.current().activeSession().ID); check: Formula((ds.ChargingSession.get($2).status="Billed") && (ds.ChargingSession.get($2).energyKWh=0.5))})
	$o.push({name: "Select a connector to report"; list: "lb_con"; row: Formula($1.net.connectors.extract("status").indexOf("Available")+1); check: Formula($1.net.connector.status="Available")})
	$o.push({name: "Report a fault: typed description is stored"; click: "btn_fault"; keys: ["tab"; "tab"; "Latch sticks"; "return"]; note: Formula($1.net.connector.id); check: Formula((ds.Fault.query("connectorID = :1"; $2).orderBy("ID desc").first().description="Latch sticks") && (ds.Connector.get($2).status="Faulted"))})
	$o.push({name: "Select a connector to withdraw"; list: "lb_con"; row: Formula($1.net.connectors.extract("status").indexOf("Available")+1); check: Formula($1.net.connector.status="Available")})
	$o.push({name: "Take offline: reason asked and applied"; click: "btn_off"; keys: ["Paving works"; "return"]; note: Formula($1.net.connector.id); check: Formula(ds.Connector.get($2).status="Offline")})
	$o.push({name: "Double-click an attention line opens Dispatch"; list: "lb_att"; row: Formula(1); dbl: True; check: Formula(($1.page=4) && ($1.dis.orderID>0))})
	$o.push({name: "Cancel work: Escape keeps it"; ready: Formula($1.dis.choose(ds.WorkOrder.query("status = :1 and title = :2"; "Open"; "Annual@").first().ID)); page: 4; click: "btn_wocancel"; keys: ["esc"]; note: Formula($1.dis.orderID); check: Formula(ds.WorkOrder.get($2).status="Open")})
	$o.push({name: "Cancel work: reason accepted"; click: "btn_wocancel"; keys: ["Raised twice"; "return"]; note: Formula($1.dis.orderID); check: Formula(ds.WorkOrder.get($2).status="Cancelled")})
	$o.push({name: "Plan a visit by clicking the board"; ready: Formula($1.capture.pickSlot($1)); page: 4; point: Formula($1.capture.boardPoint($1)); keys: ["return"]; note: Formula($1.dis.orderID); check: Formula((ds.WorkOrder.get($2).status="Scheduled") && (ds.WorkOrder.get($2).plannedStartMin=$1.capture.slot.startMin))})
	$o.push({name: "Record arrival"; click: "btn_arrive"; note: Formula($1.dis.orderID); check: Formula(ds.WorkOrder.get($2).status="On site")})
	$o.push({name: "Complete work: typed record is stored"; click: "btn_complete"; keys: ["Latch replaced"; "return"]; note: Formula($1.dis.orderID); check: Formula(ds.WorkOrder.get($2).status="Completed")})
	$o.push({name: "Select a held session"; page: 5; list: "lb_held"; row: Formula(1); check: Formula($1.bil.heldItem#Null)})
	$o.push({name: "Release a held session with a reason"; click: "btn_release"; keys: ["Readings confirmed"; "return"]; note: Formula($1.bil.heldItem.id); check: Formula(ds.ChargingSession.get($2).reviewNote="Readings confirmed")})
	$o.push({name: "Issue invoices: Escape issues nothing"; click: "btn_run"; keys: ["esc"]; note: Formula(ds.Invoice.all().length); check: Formula(ds.Invoice.all().length=$2)})
	$o.push({name: "Issue invoices: Return issues the run"; click: "btn_run"; keys: ["return"]; note: Formula(ds.Invoice.all().length+$1.bil.preview.length); check: Formula(ds.Invoice.all().length=$2)})
	$o.push({name: "Record a part payment"; click: "btn_pay"; keys: ["all"; "10"; "return"]; note: Formula($1.bil.invoiceID); check: Formula(ds.Invoice.get($2).paid()=10)})
	$o.push({name: "Select an unpaid invoice"; list: "lb_inv"; row: Formula(2); check: Formula($1.bil.invoiceID=$1.bil.invoices[1].id)})
	$o.push({name: "Issue a credit note with its reason"; click: "btn_credit"; keys: ["Wrong cost centre"; "return"]; note: Formula($1.bil.invoiceID); check: Formula(ds.Invoice.get($2).status="Credited")})
	$o.push({name: "Select a supplier bill"; page: 6; list: "lb_rec"; row: Formula(1); check: Formula($1.ene.purchaseID=$1.ene.rows[0].id)})
	$o.push({name: "Dispute a supplier bill with a reason"; click: "btn_dispute"; keys: ["Reading looks wrong"; "return"]; note: Formula($1.ene.purchaseID); check: Formula(ds.EnergyPurchase.get($2).status="Disputed")})
	$o.push({name: "Double-click a supplier bill lists its sessions"; list: "lb_rec"; row: Formula(1); dbl: True; check: Formula(($1.page=7) && ($1.sea.rows.length>0) && ($1.sea.rows.every(Formula($1.value.kind="Session"))))})
	$o.push({name: "Double-click another supplier bill"; page: 6; list: "lb_rec"; row: Formula(4); dbl: True; check: Formula(($1.page=7) && ($1.sea.rows.length>0))})
	$o.push({name: "Double-click a search result opens it"; ready: Formula($1.sea.apply({kind: "Work orders"})); page: 7; list: "lb_found"; row: Formula(1); dbl: True; check: Formula($1.page=4)})
	$o.push({name: "Save a search under a typed name"; page: 7; click: "btn_save"; keys: ["all"; "Night work"; "return"]; check: Formula($1.sea.prefs().savedSearches.extract("name").indexOf("Night work")>=0)})
	$o.push({name: "Double-click a ranked station opens the map"; page: 2; list: "lb_rank"; row: Formula(1); dbl: True; check: Formula(($1.page=1) && ($1.net.stationID=$1.perf.rows[0].stationID))})
	$o.push({name: "Draft a tariff"; page: 3; click: "btn_draft"; check: Formula($1.tar.current().status="Draft")})
	$o.push({name: "Publish a tariff on the proposed day"; click: "btn_publish"; keys: ["return"]; note: Formula($1.tar.versionID); check: Formula((ds.TariffVersion.get($2).status="Published") && (cs.Clock.me.day(ds.TariffVersion.get($2).validFromMin)=(Current date+7)))})
	$o.push({name: "Reset: Escape keeps the data"; page: 8; click: "btn_reset"; keys: ["esc"]; note: Formula(ds.ChargingSession.all().max("ID")); check: Formula(ds.ChargingSession.all().max("ID")=$2)})
	$o.push({name: "Reset: a stray Return keeps the data"; page: 8; click: "btn_reset"; keys: ["return"]; note: Formula(ds.ChargingSession.all().max("ID")); check: Formula((ds.ChargingSession.all().max("ID")=$2) && ($1.page=8))})
	$o.push({name: "Reset: the typed word rebuilds"; page: 8; click: "btn_reset"; keys: ["RESET"; "return"]; check: Formula((ds.ChargingSession.all().length>10000) && ($1.page=1) && (ds.Fault.query("description = :1"; "Latch sticks").length=0))})
	return $o

Function pickSlot($s : cs.Shell)
	var $w : cs.WorkOrderEntity:=ds.WorkOrder.query("status = :1"; "Open").first()
	This.slot:=cs.Dispatch.me.suggest($w; $s.dis.now())
	// The board plans on the half hour, so take the next half hour that is still free.
	This.slot.startMin:=(Int((This.slot.startMin+29)/30))*30
	$s.dis.choose($w.ID)
	$s.dis.day:=cs.Clock.me.dayStart(This.slot.startMin)

Function boardPoint($s : cs.Shell) : Object
	var $g : Object:=cs.Svg.me.boardGeometry()
	var $lane : Integer:=ds.Technician.query("active = :1"; True).orderBy("code").extract("ID").indexOf(This.slot.technicianID)
	var $minute : Integer:=This.slot.startMin-$s.dis.day-($g.from*60)
	return {x: 100+$g.left+(($minute+5)*($g.width-$g.left)/(($g.to-$g.from)*60)); y: 96+$g.top+($lane*$g.lane)+($g.lane/2)}

Function next($s : cs.Shell)
	If (This.step>=0)
		If (This.finish($s; This.steps[This.step]))
			This.step+=1
			This.tries:=1
		Else
			This.tries+=1
		End if
	Else
		This.step:=0
	End if
	If (This.step>=This.steps.length)
		File("/PACKAGE/Evidence/dialogs.json").setText(JSON Stringify(This.results; *))
		CANCEL
		return
	End if
	var $c : Object:=This.steps[This.step]
	If ($c.ready#Null)
		$c.ready.call(Null; $s)
	End if
	If ($c.page#Null)
		$s.go($c.page)
	End if
	If ($c.note#Null)
		This.kept:=$c.note.call(Null; $s)
	End if
	$c.kept:=This.kept
	If ($c.keys#Null) && (($c.point#Null) || OBJECT Get enabled(*; String($c.click)))
		CALL WORKER("answers"; "DEV_Answer"; Current process; Current form window; $c.keys.copy(ck shared); $c.name; Bool($c.native))
	End if
	var $x; $y; $r; $b : Integer
	Case of
		: ($c.point#Null)
			var $p : Object:=$c.point.call(Null; $s)
			$x:=$p.x
			$y:=$p.y
		: ($c.list#Null)
			OBJECT GET COORDINATES(*; $c.list; $x; $y; $r; $b)
			var $row : Integer:=$c.row.call(Null; $s)
			$x:=$x+40
			$y:=$y+LISTBOX Get headers height(*; $c.list; lk pixels)+Int(($row-0.5)*LISTBOX Get rows height(*; $c.list; lk pixels))
		Else
			OBJECT GET COORDINATES(*; $c.click; $x; $y; $r; $b)
			$x:=($x+$r)/2
			$y:=($y+$b)/2
			$c.enabled:=OBJECT Get enabled(*; $c.click)
	End case
	POST CLICK($x; $y; Current process)
	If ($c.dbl=True)
		POST CLICK($x; $y; Current process)
	End if
	SET TIMER(90)

// False asks for another try: POST CLICK pairs sometimes reach 4D as two single clicks, not as a double-click.
Function finish($s : cs.Shell; $c : Object) : Boolean
	var $ok : Boolean
	var $why : Text:=""
	Try
		$ok:=Bool($c.check.call(Null; $s; $c.kept))
	Catch
		$why:=Last errors[0].message
	End try
	If (Not($ok)) && ($c.dbl=True) && (This.tries<4)
		return False
	End if
	var $said : Text:=($c.dbl=True) ? "" : String($s.controller().message)
	This.results.push({action: $c.name; passed: $ok; result: ($why#"") ? $why : ($said+(($c.enabled=False) ? " (button disabled)" : "")+(($c.dbl=True) ? ("page "+String($s.page)+", posted "+String(This.tries)+" time(s)") : ""))})
	return True
