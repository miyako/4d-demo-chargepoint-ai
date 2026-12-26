// One day of the field team, the queue behind it, and the selected job.
property orderID; day : Integer
property queueItem; historyItem; ddTech : Object
property queue; history; technicianIDs : Collection
property dayTitle; weather; title; info; time : Text
property board : Picture

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.orderID:=0
	This.day:=0
	This.time:="09:00"

Function start()
	var $t : cs.TechnicianSelection:=ds.Technician.query("active = :1"; True).orderBy("code")
	This.technicianIDs:=$t.extract("ID")
	This.ddTech:=This.drop($t.extract("name"); "")
	// After the last shift, tomorrow is the useful day.
	This.day:=cs.Clock.me.dayStart(This.now())+((cs.Clock.me.hour(This.now())>=17) ? 1440 : 0)

Function order() : cs.WorkOrderEntity
	return (This.orderID>0) ? ds.WorkOrder.get(This.orderID) : Null

Function load()
	var $w : cs.WorkOrderEntity:=This.order()
	This.dayTitle:=cs.Clock.me.dayLabel(This.day)
	var $hours : Collection:=ds.WeatherHour.query("hourMin >= :1 and hourMin < :2"; This.day+420; This.day+1200).orderBy("hourMin").toCollection("hourMin,tempC,gustKmh,rainPct")
	This.weather:=($hours.length=0) ? "No forecast stored for this day" : ("Gusts to "+String(Round($hours.max("gustKmh"); 0))+" km/h, rain chance to "+String($hours.max("rainPct"))+" %, "+String(Round($hours.min("tempC"); 0))+"–"+String(Round($hours.max("tempC"); 0))+" °C (Open-Meteo)")
	This.board:=cs.Svg.me.board(This.day; This.now(); $w; $hours; This.tokens())
	var $rows : Collection:=[]
	var $q : cs.WorkOrderEntity
	For each ($q; ds.WorkOrder.query("status = :1"; "Open").orderBy("priority asc, dueMin asc"))
		$rows.push({id: $q.ID; priority: $q.priority; station: $q.station.name; title: $q.title; due: cs.Clock.me.label($q.dueMin)})
	End for each
	This.queue:=$rows
	If ($w=Null) && ($rows.length>0)
		This.orderID:=$rows[0].id
		$w:=This.order()
	End if
	This.select("lb_queue"; $rows; "id"; This.orderID)
	This.loadOrder()

Function loadOrder()
	var $w : cs.WorkOrderEntity:=This.order()
	If ($w=Null)
		This.title:="No work order selected"
		This.info:="Every fault has a visit. Click a job on the board to see it."
		This.history:=[]
		return
	End if
	$w.reload()
	This.title:=$w.number+" · "+$w.title
	This.info:=$w.station.name+", "+$w.station.town+" · "+$w.kind+" · priority "+String($w.priority)+" · "+$w.status+(($w.fault=Null) ? "" : (" · "+$w.fault.connector.code+" fault "+$w.fault.code))+"\nNeeds "+$w.skill.name+", about "+String($w.estimateMin)+" min · due "+cs.Clock.me.label($w.dueMin)+(($w.technician=Null) ? "" : ("\n"+$w.technician.name+", "+cs.Clock.me.dayLabel($w.plannedStartMin)+" "+cs.Clock.me.hhmm($w.plannedStartMin)+"–"+cs.Clock.me.hhmm($w.plannedEndMin)))+(($w.resolution="") ? "" : ("\nResult: "+$w.resolution))
	var $rows : Collection:=[]
	var $e : cs.AuditEventEntity
	For each ($e; ds.AuditEvent.query("subject = :1 and subjectID = :2"; "WorkOrder"; $w.ID).orderBy("atMin desc, ID desc"))
		$rows.push({when: cs.Clock.me.label($e.atMin); kind: $e.kind; detail: $e.detail; actor: $e.actor})
	End for each
	This.history:=$rows
	var $open : Boolean:=($w.status="Open") || ($w.status="Scheduled")
	OBJECT SET ENABLED(*; "btn_best"; $open)
	OBJECT SET ENABLED(*; "btn_plan"; $open)
	OBJECT SET ENABLED(*; "btn_arrive"; $w.status="Scheduled")
	OBJECT SET ENABLED(*; "btn_complete"; $w.status="On site")
	OBJECT SET ENABLED(*; "btn_wocancel"; $open)

Function choose($id : Integer)
	This.orderID:=$id
	This.message:=""
	var $w : cs.WorkOrderEntity:=This.order()
	If ($w#Null) && ($w.plannedStartMin>0)
		This.day:=cs.Clock.me.dayStart($w.plannedStartMin)
	End if

Function schedule($technicianID : Integer; $start : Integer) : Boolean
	var $w : cs.WorkOrderEntity:=This.order()
	var $r : Object:=cs.Dispatch.me.schedule($w; ds.Technician.get($technicianID); $start; This.now(); This.actor())
	If ($r.success)
		This.day:=cs.Clock.me.dayStart($start)
	End if
	This.load()
	var $late : Boolean:=($start+$w.estimateMin)>$w.dueMin
	return This.report($r; "Visit planned with "+ds.Technician.get($technicianID).name+", "+cs.Clock.me.dayLabel($start)+" "+cs.Clock.me.hhmm($start)+"."+($late ? " It is after the due time." : " Within the due time."))

Function best() : Boolean
	var $slot : Object:=cs.Dispatch.me.suggest(This.order(); This.now())
	If ($slot=Null)
		This.message:="No qualified technician is free in the next seven days."
		return False
	End if
	return This.schedule($slot.technicianID; $slot.startMin)

Function finish($result : Object; $done : Text)
	This.load()
	This.report($result; $done)

Function clicked($name : Text)
	var $w : cs.WorkOrderEntity:=This.order()
	Case of
		: ($name="btn_dprev") || ($name="btn_dnext")
			This.day+=($name="btn_dprev") ? -1440 : 1440
			This.load()
		: ($name="btn_dtoday")
			This.day:=cs.Clock.me.dayStart(This.now())
			This.load()
		: ($name="pic_board")
			This.boardClick()
		: ($w=Null)
			This.message:="Select a work order first."
		: ($name="btn_best")
			This.best()
		: ($name="btn_plan")
			If (Not(Match regex("^\\d{1,2}:\\d{2}$"; This.time)))
				This.message:="Enter the time as hours and minutes, for example 10:30."
			Else
				var $parts : Collection:=Split string(This.time; ":")
				This.schedule(This.technicianIDs[This.ddTech.index]; This.day+(Num($parts[0])*60)+Num($parts[1]))
			End if
		: ($name="btn_arrive")
			This.finish(cs.Dispatch.me.arrive($w; This.now(); This.actor()); "Arrival recorded.")
		: ($name="btn_complete")
			var $done : Text:=Request("What was done? It goes on the service record."; ""; "Complete"; "Cancel")
			If (OK=1)
				This.finish(cs.Dispatch.me.complete($w; $done; This.now(); This.actor()); "Completed. The connector is back in use if no other fault is open.")
			End if
		: ($name="btn_wocancel")
			var $why : Text:=Request("Why is this work cancelled?"; ""; "Cancel the work"; "Keep it")
			If (OK=1)
				This.finish(cs.Dispatch.me.cancel($w; $why; This.now(); This.actor()); "Cancelled.")
			End if
		: ($name="btn_woprev")
			cs.Documents.me.preview(cs.Documents.me.workOrder($w))
		: ($name="btn_wopdf")
			This.savePDF(cs.Documents.me.workOrder($w); $w.number+".pdf")
	End case

Function boardClick()
	var $id : Text:=SVG Find element ID by coordinates(*; "pic_board"; MouseX; MouseY)
	Case of
		: ($id="w_@")
			This.choose(Num(Substring($id; 3)))
			This.load()
		: ($id="t_@") && (This.order()#Null)
			var $t : cs.TechnicianEntity:=ds.Technician.get(Num(Substring($id; 3)))
			var $start : Integer:=This.day+cs.Svg.me.boardMinute(MouseX)
			CONFIRM("Plan "+This.order().number+" with "+$t.name+" at "+cs.Clock.me.hhmm($start)+"?"; "Plan the visit"; "Cancel")
			If (OK=1)
				This.schedule($t.ID; $start)
			End if
	End case

Function selected($name : Text)
	If ($name="lb_queue") && (This.queueItem#Null)
		This.orderID:=This.queueItem.id
		This.message:=""
		This.load()
	End if
