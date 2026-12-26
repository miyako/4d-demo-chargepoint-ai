// Faults, work orders and technician scheduling.
// Work order: Open → Scheduled → On site → Completed, or Cancelled from the first two.
singleton Class constructor()

// A fault takes its connector out of use and raises the corrective work order, all or nothing.
Function reportFault($connector : cs.ConnectorEntity; $code : Text; $severity : Text; $description : Text; $source : Text; $atMin : Integer; $actor : Text) : Object
	If ($connector=Null) || ($description="")
		return {success: False; message: "Choose a connector and describe the fault."}
	End if
	$connector.reload()
	If ($connector.status="Charging")
		return {success: False; message: $connector.code+" is charging a vehicle. End the session first."}
	End if
	If ($connector.openFaults().query("code = :1"; $code).length>0)
		return {success: False; message: "Fault "+$code+" is already open on "+$connector.code+"."}
	End if
	return cs.Db.me.atomic(Formula(cs.Dispatch.me._reportFault($connector; $code; $severity; $description; $source; $atMin; $actor)))

Function _reportFault($c : cs.ConnectorEntity; $code : Text; $severity : Text; $description : Text; $source : Text; $atMin : Integer; $actor : Text) : Object
	var $f : cs.FaultEntity:=ds.Fault.new()
	$f.number:="F-"+String(cs.Db.me.nextNumber("fault"); "00000")
	$f.connector:=$c
	$f.code:=$code
	$f.severity:=$severity
	$f.description:=$description
	$f.source:=$source
	$f.status:="Open"
	$f.reportedMin:=$atMin
	cs.Db.me.save($f)
	If ($c.status#"Faulted")
		cs.Network.me.setStatus($c; "Faulted"; $f.number+" "+$code; $atMin; $actor)
	End if
	var $w : cs.WorkOrderEntity:=ds.WorkOrder.new()
	$w.number:="WO-"+String(cs.Db.me.nextNumber("workorder"); "00000")
	$w.station:=$c.station
	$w.fault:=$f
	$w.skill:=This.skillFor($code)
	$w.kind:="Corrective"
	$w.title:=$description
	$w.priority:={Critical: 1; Major: 2; Minor: 3}[$severity]
	$w.status:="Open"
	$w.raisedMin:=$atMin
	$w.dueMin:=$atMin+({Critical: 1440; Major: 2880; Minor: 10080}[$severity])
	$w.estimateMin:={Critical: 120; Major: 90; Minor: 60}[$severity]
	cs.Db.me.save($w)
	cs.Audit.me.log("WorkOrder"; $w.ID; "Raised"; $f.number+" on "+$c.code+": "+$description; $atMin; $actor)
	return {faultID: $f.ID; workOrderID: $w.ID}

// Fault codes: 1xx network, 2xx power electronics, 3xx mechanical, 4xx safety/earth.
Function skillFor($code : Text) : cs.SkillEntity
	var $skill : Text:={E1: "COMMS"; E2: "HV"; E3: "MECH"; E4: "HV"}[Substring($code; 1; 2)]
	return ds.Skill.query("code = :1"; ($skill="") ? "MECH" : $skill).first()

// The technician's jobs that could touch the window, in time order.
Function jobs($technicianID : Integer; $fromMin : Integer; $toMin : Integer; $exceptID : Integer) : cs.WorkOrderSelection
	return ds.WorkOrder.query("technicianID = :1 and status # :2 and status # :3 and ID # :4 and plannedStartMin < :5 and plannedEndMin > :6"; $technicianID; "Cancelled"; "Open"; $exceptID; $toMin; $fromMin).orderBy("plannedStartMin asc")

// Everything that prevents this visit. Empty means it can be booked.
Function problems($w : cs.WorkOrderEntity; $t : cs.TechnicianEntity; $start : Integer; $end : Integer) : Collection
	var $out : Collection:=[]
	If ($w.status#"Open") && ($w.status#"Scheduled")
		$out.push($w.number+" is "+Lowercase($w.status)+" and can no longer be planned.")
	End if
	If (Not($t.active))
		$out.push($t.name+" is not on active duty.")
	End if
	If ($t.skills.query("skillID = :1"; $w.skillID).length=0)
		$out.push($t.name+" does not hold the skill "+$w.skill.name+".")
	End if
	If ($end<=$start)
		$out.push("The visit must end after it starts.")
	End if
	If (cs.Clock.me.dayStart($start)#cs.Clock.me.dayStart($end)) || (($start%1440)<($t.shiftFromHour*60)) || (($end%1440)>($t.shiftToHour*60))
		$out.push("Outside the shift of "+$t.name+" ("+String($t.shiftFromHour)+":00–"+String($t.shiftToHour)+":00).")
	End if
	var $job : cs.WorkOrderEntity
	For each ($job; This.jobs($t.ID; $start-240; $end+240; $w.ID))
		var $travel : Integer:=cs.Geo.me.travelMin($w.station.lat; $w.station.lon; $job.station.lat; $job.station.lon)
		If (($job.plannedStartMin-$travel)<$end) && (($job.plannedEndMin+$travel)>$start)
			$out.push("Clashes with "+$job.number+" at "+$job.station.name+" ("+cs.Clock.me.hhmm($job.plannedStartMin)+"–"+cs.Clock.me.hhmm($job.plannedEndMin)+(($travel>0) ? (", "+String($travel)+" min drive") : "")+").")
		End if
	End for each
	return $out

Function schedule($w : cs.WorkOrderEntity; $t : cs.TechnicianEntity; $start : Integer; $now : Integer; $actor : Text) : Object
	If ($w=Null) || ($t=Null)
		return {success: False; message: "Choose a work order and a technician."}
	End if
	$w.reload()
	If ($start<$now)
		return {success: False; message: "A visit cannot be planned in the past."}
	End if
	If ($w.technicianID=$t.ID) && ($w.plannedStartMin=$start) && ($w.status="Scheduled")
		return {success: True; unchanged: True}
	End if
	return cs.Db.me.atomic(Formula(cs.Dispatch.me._schedule($w; $t.ID; $start; $now; $actor)))

// The technician record is locked so that two dispatchers cannot fill the same gap.
Function _schedule($w : cs.WorkOrderEntity; $technicianID : Integer; $start : Integer; $now : Integer; $actor : Text) : Object
	var $t : cs.TechnicianEntity:=ds.Technician.get($technicianID)
	If (Not($t.lock(dk reload if stamp changed).success))
		throw(1301; $t.name+" is being scheduled by another user. Try again.")
	End if
	var $end : Integer:=$start+$w.estimateMin
	var $problems : Collection:=This.problems($w; $t; $start; $end)
	If ($problems.length>0)
		$t.unlock()
		throw(1302; $problems.join(" "))
	End if
	var $moved : Boolean:=($w.status="Scheduled")
	$w.technician:=$t
	$w.plannedStartMin:=$start
	$w.plannedEndMin:=$end
	$w.status:="Scheduled"
	cs.Db.me.save($w)
	$t.revision:=$t.revision+1
	cs.Db.me.save($t)
	$t.unlock()
	cs.Audit.me.log("WorkOrder"; $w.ID; ($moved ? "Moved" : "Scheduled"); $t.name+", "+cs.Clock.me.label($start)+"–"+cs.Clock.me.hhmm($end); $now; $actor)
	return {}

// Earliest feasible visit over all qualified technicians; ties go to the shorter drive from the job before.
Function suggest($w : cs.WorkOrderEntity; $now : Integer) : Object
	var $first : Integer:=((($now+30)\30)+1)*30
	var $qualified : Collection:=[]
	var $t : cs.TechnicianEntity
	For each ($t; ds.Technician.query("active = :1 and skills.skillID = :2"; True; $w.skillID).orderBy("code"))
		$qualified.push($t)
	End for each
	var $step : Integer
	For ($step; 0; 335)
		var $start : Integer:=$first+($step*30)
		var $best : Object:=Null
		For each ($t; $qualified)
			If (($start%1440)>=($t.shiftFromHour*60)) && ((($start%1440)+$w.estimateMin)<=($t.shiftToHour*60))
				If (This.problems($w; $t; $start; $start+$w.estimateMin).length=0)
					var $drive : Integer:=This.driveFrom($t; $w.station; $start)
					If ($best=Null) || ($drive<$best.travelMin)
						$best:={technicianID: $t.ID; name: $t.name; startMin: $start; travelMin: $drive; late: ($start+$w.estimateMin)>$w.dueMin}
					End if
				End if
			End if
		End for each
		If ($best#Null)
			return $best
		End if
	End for
	return Null

// Driving minutes from the technician's previous job that day, or from home.
Function driveFrom($t : cs.TechnicianEntity; $station : cs.StationEntity; $start : Integer) : Integer
	var $before : cs.WorkOrderEntity:=This.jobs($t.ID; cs.Clock.me.dayStart($start); $start; 0).last()
	If ($before=Null)
		return cs.Geo.me.travelMin($t.lat; $t.lon; $station.lat; $station.lon)
	End if
	return cs.Geo.me.travelMin($before.station.lat; $before.station.lon; $station.lat; $station.lon)

Function arrive($w : cs.WorkOrderEntity; $atMin : Integer; $actor : Text) : Object
	$w.reload()
	If ($w.status#"Scheduled")
		return {success: False; message: "Only a scheduled visit can start (it is "+Lowercase($w.status)+")."}
	End if
	return cs.Db.me.atomic(Formula(cs.Dispatch.me._move($w; "On site"; $atMin; ""; $actor)))

Function complete($w : cs.WorkOrderEntity; $resolution : Text; $atMin : Integer; $actor : Text) : Object
	$w.reload()
	If ($w.status#"On site")
		return {success: False; message: "Record the arrival on site before completing the work."}
	End if
	If ($resolution="")
		return {success: False; message: "Describe what was done; it goes on the service record."}
	End if
	return cs.Db.me.atomic(Formula(cs.Dispatch.me._complete($w; $resolution; $atMin; $actor)))

// Closing the work resolves the fault and frees the connector, unless another fault is still open on it.
Function _complete($w : cs.WorkOrderEntity; $resolution : Text; $atMin : Integer; $actor : Text) : Object
	This._move($w; "Completed"; $atMin; $resolution; $actor)
	var $f : cs.FaultEntity:=$w.fault
	If ($f#Null)
		$f.status:="Resolved"
		$f.resolvedMin:=$atMin
		cs.Db.me.save($f)
		var $c : cs.ConnectorEntity:=ds.Connector.get($f.connectorID)
		If ($c.openFaults().length=0) && ($c.status="Faulted")
			cs.Network.me.setStatus($c; "Available"; $w.number+" completed"; $atMin; $actor)
		End if
	End if
	return {}

Function cancel($w : cs.WorkOrderEntity; $reason : Text; $atMin : Integer; $actor : Text) : Object
	$w.reload()
	If ($w.status#"Open") && ($w.status#"Scheduled")
		return {success: False; message: "Work that has started cannot be cancelled."}
	End if
	If ($w.fault#Null) && ($w.fault.status#"Resolved")
		return {success: False; message: "This order repairs an open fault. Complete it instead of cancelling."}
	End if
	If ($reason="")
		return {success: False; message: "Give a reason for the cancellation."}
	End if
	return cs.Db.me.atomic(Formula(cs.Dispatch.me._move($w; "Cancelled"; $atMin; $reason; $actor)))

Function _move($w : cs.WorkOrderEntity; $status : Text; $atMin : Integer; $note : Text; $actor : Text) : Object
	$w.status:=$status
	Case of
		: ($status="On site")
			$w.startedMin:=$atMin
		: ($status="Completed") || ($status="Cancelled")
			$w.completedMin:=$atMin
			$w.resolution:=$note
	End case
	cs.Db.me.save($w)
	cs.Audit.me.log("WorkOrder"; $w.ID; $status; ($note="") ? $w.title : $note; $atMin; $actor)
	return {}
