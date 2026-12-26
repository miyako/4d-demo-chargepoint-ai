// Deterministic synthetic network. The same anchor minute always yields the same records.
// Towns are real; operator, sites, people, companies and all activity are invented.
property anchor; s1; s2; s3; historyDays : Integer
property faultWindows : Object
property busy : Object

Class constructor($anchorMin : Integer)
	This.anchor:=$anchorMin
	This.s1:=1931
	This.s2:=8089
	This.s3:=20147
	This.historyDays:=150
	This.faultWindows:={}
	This.busy:={}

// Wichmann–Hill generator, so the dataset does not depend on 4D's Random. 0 ≤ result < 1
Function u() : Real
	This.s1:=(171*This.s1)%30269
	This.s2:=(172*This.s2)%30307
	This.s3:=(170*This.s3)%30323
	return Dec(((This.s1/30269)+(This.s2/30307))+(This.s3/30323))

Function next($bound : Integer) : Integer
	return Int(This.u()*$bound)

Function pick($list : Collection) : Variant
	return $list[This.next($list.length)]

Function isEmpty() : Boolean
	return ds.Station.all().length=0

Function run() : Object
	If (Not(This.isEmpty()))
		return {success: True; skipped: True}
	End if
	var $me : cs.Seeder:=This
	return cs.Db.me.atomic(Formula($me._seed()))

// Demonstration reset. Only the explicit, confirmed command in Settings calls this.
Function reset() : Object
	var $me : cs.Seeder:=This
	var $result : Object:=cs.Db.me.atomic(Formula($me._wipe()))
	return $result.success ? This.run() : $result

Function _wipe() : Object
	var $name : Text
	For each ($name; ["AuditEvent"; "Payment"; "InvoiceSession"; "InvoiceLine"; "Invoice"; "BillingRun"; "EnergyPurchase"; "Supplier"; "WorkOrder"; "TechnicianSkill"; "Technician"; "Skill"; "Fault"; "SessionBand"; "ChargingSession"; "Contract"; "Customer"; "ConnectorEvent"; "Connector"; "Charger"; "Station"; "TariffBand"; "TariffVersion"; "TariffPlan"; "Counter"])
		If (ds[$name].all().drop().length>0)
			throw(1010; "Records are locked in "+$name+"; reset cancelled.")
		End if
	End for each
	cs.Rating.me.cache:={}
	return {}

Function _make($dataclass : 4D.DataClass; $values : Object) : 4D.Entity
	var $e : 4D.Entity:=$dataclass.new()
	$e.fromObject($values)
	cs.Db.me.save($e)
	return $e

Function _bulk($dataclass : 4D.DataClass; $rows : Collection)
	var $from : Integer
	For ($from; 0; $rows.length-1; 500)
		$dataclass.fromCollection($rows.slice($from; $from+500))
	End for
	If (Last errors#Null) && (Last errors.length>0)
		throw(1011; "The sample rows were refused: "+Last errors[0].message)
	End if

Function _seed() : Object
	This._tariffs()
	This._network()
	This._people()
	This._customers()
	This._faults()
	This._sessions()
	This._energy()
	This._bills()
	This._today()
	return {sessions: ds.ChargingSession.all().length}

Function _band($v : cs.TariffVersionEntity; $kind : Text; $from : Integer; $to : Integer; $label : Text; $price : Real)
	This._make(ds.TariffBand; {versionID: $v.ID; dayKind: $kind; fromHour: $from; toHour: $to; label: $label; pricePerKWh: $price})

// Two published versions per plan: the second took over 60 days before the anchor.
Function _tariffs()
	var $r : Collection
	For each ($r; [["RAPID"; "Rapid & Hub"; "Motorway and trunk-road hubs"; 0.24; 0.49; 0.62; 0; 0.35; 10]; ["TOWN"; "Town & Street"; "Kerbside and town car parks"; 0.21; 0.38; 0.46; 0.25; 0.08; 60]; ["DEST"; "Destination"; "Beaches, hotels and attractions"; 0.22; 0.41; 0.52; 0; 0.12; 45]; ["DEPOT"; "Depot & Workplace"; "Shared fleet depots"; 0.18; 0.33; 0.39; 0; 0.05; 120]])
		var $p : cs.TariffPlanEntity:=This._make(ds.TariffPlan; {code: $r[0]; name: $r[1]; description: $r[2]})
		var $n : Integer
		For ($n; 1; 2)
			var $f : Real:=($n=1) ? 0.95 : 1
			var $v : cs.TariffVersionEntity:=This._make(ds.TariffVersion; {planID: $p.ID; version: $n; status: "Published"; validFromMin: ($n=1) ? 1440 : cs.Clock.me.dayStart(This.anchor-(60*1440)); publishedMin: ($n=1) ? 60 : (This.anchor-(75*1440)); sessionFee: $r[6]; idleFeePerMin: $r[7]; idleGraceMin: $r[8]; note: ($n=1) ? "Opening tariff" : "Autumn wholesale increase"})
			This._band($v; "Weekday"; 0; 7; "Overnight"; Round($r[3]*$f; 3))
			This._band($v; "Weekday"; 7; 16; "Day"; Round($r[4]*$f; 3))
			This._band($v; "Weekday"; 16; 20; "Peak"; Round($r[5]*$f; 3))
			This._band($v; "Weekday"; 20; 24; "Evening"; Round($r[4]*$f; 3))
			This._band($v; "Weekend"; 0; 8; "Overnight"; Round($r[3]*$f; 3))
			This._band($v; "Weekend"; 8; 24; "Weekend day"; Round(($r[4]*0.96)*$f; 3))
		End for
	End for each

Function _network()
	var $plan : Object:={}
	var $p : cs.TariffPlanEntity
	For each ($p; ds.TariffPlan.all())
		$plan[$p.code]:=$p.ID
	End for each
	var $serial : Integer:=4000
	var $r : Collection
	// code, name, town, lat, lon, type, popularity is derived from type
	For each ($r; [["PNZ"; "Mount's Bay Quay"; "Penzance"; 50.119; -5.532; "Destination"]; ["STI"; "St Ives Park & Ride"; "St Ives"; 50.203; -5.488; "Destination"]; ["HEL"; "Helston Market Street"; "Helston"; 50.103; -5.274; "Street"]; ["FAL"; "Falmouth Docks Road"; "Falmouth"; 50.152; -5.062; "Street"]; ["RED"; "Scorrier Interchange"; "Redruth"; 50.253; -5.190; "Hub"]; ["TRU"; "Truro Riverside"; "Truro"; 50.261; -5.047; "Street"]; ["NQY"; "Newquay Headland"; "Newquay"; 50.416; -5.080; "Destination"]; ["AUS"; "St Austell Claylands"; "St Austell"; 50.342; -4.780; "Depot"]; ["BOD"; "Bodmin Moor Hub"; "Bodmin"; 50.462; -4.690; "Hub"]; ["WAD"; "Wadebridge Camel Trail"; "Wadebridge"; 50.517; -4.834; "Destination"]; ["LAU"; "Launceston A30 Hub"; "Launceston"; 50.632; -4.350; "Hub"]; ["LIS"; "Liskeard Station Yard"; "Liskeard"; 50.447; -4.468; "Street"]; ["BUD"; "Bude Canal Basin"; "Bude"; 50.829; -4.546; "Destination"]; ["SAL"; "Saltash Gateway"; "Saltash"; 50.411; -4.232; "Street"]; ["PLY"; "Plymouth Derriford"; "Plymouth"; 50.418; -4.115; "Hub"]; ["PLB"; "Plymouth Waterfront"; "Plymouth"; 50.366; -4.133; "Street"]; ["TAV"; "Tavistock Bedford Car Park"; "Tavistock"; 50.549; -4.144; "Street"]; ["IVY"; "Ivybridge Lee Mill Depot"; "Ivybridge"; 50.385; -3.975; "Depot"]; ["KIN"; "Kingsbridge Quay"; "Kingsbridge"; 50.283; -3.777; "Destination"]; ["TOT"; "Totnes Steamer Quay"; "Totnes"; 50.428; -3.683; "Street"]; ["TOR"; "Torquay Seafront"; "Torquay"; 50.461; -3.538; "Destination"]; ["NEW"; "Newton Abbot Racecourse"; "Newton Abbot"; 50.538; -3.602; "Hub"]; ["OKE"; "Okehampton Dartmoor Hub"; "Okehampton"; 50.735; -3.985; "Hub"]; ["EXE"; "Exeter Gateway"; "Exeter"; 50.716; -3.467; "Hub"]; ["EXQ"; "Exeter Quayside"; "Exeter"; 50.718; -3.533; "Street"]; ["EXM"; "Exmouth Marine Way"; "Exmouth"; 50.618; -3.415; "Destination"]; ["TIV"; "Tiverton Parkway Depot"; "Tiverton"; 50.913; -3.365; "Depot"]; ["BAR"; "Barnstaple Pilton"; "Barnstaple"; 51.082; -4.060; "Hub"]; ["BID"; "Bideford Quay"; "Bideford"; 51.018; -4.204; "Street"]; ["ILF"; "Ilfracombe Harbour"; "Ilfracombe"; 51.209; -4.112; "Destination"]])
		var $kind : Text:=$r[5]
		var $grid : Object:={Hub: 800; Depot: 400; Destination: 200; Street: 100}
		var $plans : Object:={Hub: "RAPID"; Depot: "DEPOT"; Destination: "DEST"; Street: "TOWN"}
		var $planCode : Text:=$plans[$kind]
		var $s : cs.StationEntity:=This._make(ds.Station; {code: $r[0]; name: $r[1]; town: $r[2]; lat: $r[3]; lon: $r[4]; siteType: $kind; hostName: $r[2]+(($kind="Depot") ? " Fleet Park Ltd" : (($kind="Hub") ? " Services Ltd" : " Town Council")); gridKW: $grid[$kind]; openedMin: 1440+(This.next(300)*1440); planID: $plan[$planCode]})
		// maker, max kW, then plug/power pairs
		var $units : Collection
		Case of
			: ($kind="Hub")
				$units:=[["Kelder"; 300; "CCS"; 300; "CCS"; 300]; ["Kelder"; 150; "CCS"; 150; "CHAdeMO"; 50]; ["Ostro"; 22; "Type 2"; 22; "Type 2"; 22]]
			: ($kind="Depot")
				$units:=[["Kelder"; 150; "CCS"; 150; "CCS"; 150]; ["Ostro"; 22; "Type 2"; 22; "Type 2"; 22]]
			: ($kind="Destination")
				$units:=[["Marlow"; 50; "CCS"; 50; "CHAdeMO"; 50]; ["Ostro"; 22; "Type 2"; 22; "Type 2"; 22]]
			Else
				$units:=[["Ostro"; 22; "Type 2"; 22; "Type 2"; 22]; ["Ostro"; 22; "Type 2"; 22; "Type 2"; 22]]
		End case
		var $n : Integer:=0
		var $m : Collection
		For each ($m; $units)
			$n+=1
			$serial+=7+This.next(40)
			var $c : cs.ChargerEntity:=This._make(ds.Charger; {stationID: $s.ID; code: $r[0]+"-"+String($n); maker: $m[0]+" "+String($m[1]); maxKW: $m[1]; serial: Uppercase(Substring($m[0]; 1; 2))+String($serial); installedMin: $s.openedMin; warrantyUntilMin: $s.openedMin+(1095*1440)})
			var $k : Integer
			For ($k; 0; 1)
				This._make(ds.Connector; {chargerID: $c.ID; code: $c.code+(($k=0) ? "A" : "B"); plug: $m[2+($k*2)]; powerKW: $m[3+($k*2)]; status: "Available"; statusSinceMin: This.anchor-(This.historyDays*1440); meterKWh: 1000+This.next(9000); revision: 1})
			End for
		End for each
	End for each

Function _people()
	var $r : Collection
	For each ($r; [["HV"; "High-voltage and earthing"]; ["COMMS"; "Network and payment"]; ["MECH"; "Mechanical and cables"]; ["INSP"; "Statutory inspection"]])
		This._make(ds.Skill; {code: $r[0]; name: $r[1]})
	End for each
	For each ($r; [["T1"; "Morwenna Hale"; "Truro"; 50.263; -5.051; 8; 17; "HV,MECH"]; ["T2"; "Jago Pender"; "Bodmin"; 50.467; -4.718; 7; 16; "COMMS,MECH"]; ["T3"; "Asha Coombes"; "Plymouth"; 50.376; -4.143; 8; 17; "HV,COMMS,INSP"]; ["T4"; "Tom Ridd"; "Exeter"; 50.722; -3.533; 8; 17; "HV,MECH,INSP"]; ["T5"; "Lena Varga"; "Barnstaple"; 51.080; -4.060; 9; 18; "COMMS,MECH"]; ["T6"; "Kit Osei"; "Newton Abbot"; 50.529; -3.611; 11; 20; "COMMS,HV"]])
		var $t : cs.TechnicianEntity:=This._make(ds.Technician; {code: $r[0]; name: $r[1]; homeTown: $r[2]; lat: $r[3]; lon: $r[4]; shiftFromHour: $r[5]; shiftToHour: $r[6]; active: True; revision: 1})
		This.busy[String($t.ID)]:=[]
		var $code : Text
		For each ($code; Split string($r[7]; ","))
			This._make(ds.TechnicianSkill; {technicianID: $t.ID; skillID: ds.Skill.query("code = :1"; $code).first().ID})
		End for each
	End for each

Function _customers()
	var $from : Integer:=cs.Clock.me.dayStart(This.anchor-(300*1440))
	var $r : Collection
	var $i : Integer:=0
	// name, kind, town, discount %, monthly fee, weight in the session mix, payment days
	For each ($r; [["Walk-up drivers"; "Walk-up"; ""; 0; 0; 0; 0]; ["Tamar Parcels Ltd"; "Fleet"; "Saltash"; 12; 95; 9; 30]; ["Clay Country Care"; "Fleet"; "St Austell"; 10; 75; 7; 30]; ["Moorstone Vets"; "Business"; "Bodmin"; 5; 25; 3; 14]; ["Blue Door Taxis"; "Fleet"; "Plymouth"; 14; 120; 11; 14]; ["Exe Valley Foods"; "Fleet"; "Exeter"; 12; 95; 8; 30]; ["Northcombe Surveyors"; "Business"; "Barnstaple"; 5; 25; 3; 30]; ["Lantern Hotels"; "Business"; "Torquay"; 8; 40; 4; 30]; ["Sandpiper Car Club"; "Fleet"; "Falmouth"; 15; 150; 10; 30]; ["ElectraRoam Network"; "Roaming"; "Bristol"; 6; 0; 9; 45]; ["PlugLink Europe"; "Roaming"; "Utrecht"; 6; 0; 6; 45]; ["Penrose & Daughters"; "Business"; "Penzance"; 5; 25; 2; 14]; ["Hartland Broadband"; "Fleet"; "Bideford"; 10; 75; 6; 30]; ["Dart Estuary Homes"; "Business"; "Totnes"; 5; 25; 2; 30]; ["Greenlane District Nurses"; "Fleet"; "Newton Abbot"; 16; 0; 8; 30]; ["Wren Mobile Library"; "Business"; "Launceston"; 8; 20; 2; 30]; ["Kestrel Couriers"; "Fleet"; "Exeter"; 11; 90; 6; 14]])
		$i+=1
		var $c : cs.CustomerEntity:=This._make(ds.Customer; {code: "C"+String($i-1; "000"); name: $r[0]; kind: $r[1]; email: ($i=1) ? "" : ("accounts"+String($i-1)+"@customer.example"); address: ($i=1) ? "" : (String(3+This.next(90))+" Example Street, "+$r[2])})
		If ($i>1)
			// Kestrel's contract lapsed at the middle of last month; its drivers kept charging.
			var $end : Integer:=($r[0]="Kestrel@") ? (cs.Clock.me.monthStart(This.anchor; -1)+(17*1440)) : cs.Clock.me.dayStart(This.anchor+((90+This.next(400))*1440))
			This._make(ds.Contract; {number: "K-"+String(2100+($i*13)); customerID: $c.ID; startMin: $from; endMin: $end; discountPct: $r[3]; monthlyFee: $r[4]; creditLimit: 500+($r[5]*250); paymentDays: $r[6]; status: "Active"})
		End if
	End for each

// Repaired faults of the past months. Their windows are kept so that no session overlaps them.
Function _faults()
	var $catalogue : Collection:=[["E101"; "Major"; "Charger offline: no contact with back office"]; ["E104"; "Minor"; "Payment terminal declines every card"]; ["E203"; "Critical"; "Rectifier module over-temperature"]; ["E207"; "Major"; "Output power limited to half"]; ["E302"; "Minor"; "Cable retractor jammed"]; ["E305"; "Major"; "Connector latch broken"]; ["E401"; "Critical"; "Residual-current device tripped"]]
	var $start : Integer:=This.anchor-(This.historyDays*1440)
	var $c : cs.ConnectorEntity
	For each ($c; ds.Connector.all().orderBy("code"))
		This.faultWindows[String($c.ID)]:=[]
		If (This.u()<0.42)
			// Rectifiers exist only in DC chargers; an AC post's fault comes from the other rows.
			var $f : Collection:=This.pick(($c.powerKW>22) ? $catalogue : $catalogue.filter(Formula(Substring($1.value[0]; 1; 2)#"E2")))
			var $at : Integer:=$start+(This.next(This.historyDays-12)*1440)+(This.next(1440))
			var $skill : cs.SkillEntity:=cs.Dispatch.me.skillFor($f[0])
			var $length : Integer:={Critical: 120; Major: 90; Minor: 60}[$f[1]]
			var $waits : Object:={Critical: 90; Major: 1200; Minor: 4000}
			var $wait : Integer:=$waits[$f[1]]
			var $visit : Object:=This._visit($c.charger.station; $skill; $at+$wait; $length)
			var $fault : cs.FaultEntity:=This._make(ds.Fault; {number: "F-"+String(cs.Db.me.nextNumber("fault"); "00000"); connectorID: $c.ID; code: $f[0]; severity: $f[1]; description: $f[2]; source: (This.u()<0.6) ? "Telemetry" : "Driver call"; status: "Resolved"; reportedMin: $at; resolvedMin: $visit.end})
			This._make(ds.ConnectorEvent; {connectorID: $c.ID; atMin: $at; status: "Faulted"; reason: $fault.number+" "+$f[0]; actor: "history"})
			This._make(ds.ConnectorEvent; {connectorID: $c.ID; atMin: $visit.end; status: "Available"; reason: "Returned after repair"; actor: "history"})
			var $w : cs.WorkOrderEntity:=This._make(ds.WorkOrder; {number: "WO-"+String(cs.Db.me.nextNumber("workorder"); "00000"); stationID: $c.charger.stationID; faultID: $fault.ID; technicianID: $visit.technicianID; skillID: $skill.ID; kind: "Corrective"; title: $f[2]; priority: {Critical: 1; Major: 2; Minor: 3}[$f[1]]; status: "Completed"; raisedMin: $at; dueMin: $at+({Critical: 1440; Major: 2880; Minor: 10080}[$f[1]]); estimateMin: $length; plannedStartMin: $visit.start; plannedEndMin: $visit.end; startedMin: $visit.start; completedMin: $visit.end; resolution: This.pick(["Module replaced and load tested"; "Firmware updated, link restored"; "Part replaced, test charge passed"; "Cleaned, adjusted and tested"])})
			This._make(ds.AuditEvent; {subject: "WorkOrder"; subjectID: $w.ID; atMin: $at; kind: "Raised"; actor: "history"; detail: $fault.number+" on "+$c.code})
			This._make(ds.AuditEvent; {subject: "WorkOrder"; subjectID: $w.ID; atMin: $visit.end; kind: "Completed"; actor: "history"; detail: $w.resolution})
			This.faultWindows[String($c.ID)].push({from: $at-240; to: $visit.end+30})
		End if
	End for each

// First free visit after $after, leaving an hour between jobs for driving.
Function _visit($station : cs.StationEntity; $skill : cs.SkillEntity; $after : Integer; $length : Integer) : Object
	var $techs : cs.TechnicianSelection:=ds.Technician.query("skills.skillID = :1"; $skill.ID).orderBy("code")
	var $t : Integer:=(($after\30)+1)*30
	var $tries : Integer
	For ($tries; 1; 2000)
		var $tech : cs.TechnicianEntity
		For each ($tech; $techs)
			If (($t%1440)>=($tech.shiftFromHour*60)) && ((($t%1440)+$length)<=($tech.shiftToHour*60))
				var $clash : Boolean:=False
				var $slot : Object
				For each ($slot; This.busy[String($tech.ID)])
					If ($t<($slot.end+150)) && (($t+$length+150)>$slot.start)
						$clash:=True
					End if
				End for each
				If (Not($clash))
					$slot:={technicianID: $tech.ID; start: $t; end: $t+$length}
					This.busy[String($tech.ID)].push($slot)
					return $slot
				End if
			End if
		End for each
		$t+=30
	End for
	throw(1012; "No technician could be found for the sample visit.")

// Walks each connector from the start of the history to the anchor, so sessions never overlap.
Function _sessions()
	var $rows : Collection:=[]
	var $bands : Collection:=[]
	var $walkup : cs.CustomerEntity:=ds.Customer.query("kind = :1"; "Walk-up").first()
	var $wheel : Collection:=[]
	var $k : cs.ContractEntity
	For each ($k; ds.Contract.all().orderBy("number"))
		var $info : Object:={customerID: $k.customerID; contractID: $k.ID; discountPct: $k.discountPct}
		var $i : Integer
		For ($i; 1; ($k.creditLimit-500)/250)
			$wheel.push($info)
		End for
	End for each
	var $versions : Object:={}
	var $v : cs.TariffVersionEntity
	For each ($v; ds.TariffVersion.all())
		$versions[String($v.planID)+"/"+String($v.version)]:={ID: $v.ID; sessionFee: $v.sessionFee; idleFeePerMin: $v.idleFeePerMin; idleGraceMin: $v.idleGraceMin}
	End for each
	var $switch : Integer:=cs.Clock.me.dayStart(This.anchor-(60*1440))
	var $first : Integer:=cs.Clock.me.dayStart(This.anchor)-(This.historyDays*1440)
	var $lastMonth : Integer:=cs.Clock.me.monthStart(This.anchor; -1)
	var $thisMonth : Integer:=cs.Clock.me.monthStart(This.anchor; 0)
	var $odd : Integer:=0
	var $starts : Collection:=[7; 8; 8; 9; 9; 10; 11; 12; 12; 13; 13; 14; 15; 16; 17; 17; 17; 18; 18; 19; 20; 21; 22; 23; 5; 1]
	var $c : cs.ConnectorEntity
	For each ($c; ds.Connector.all().orderBy("code"))
		var $station : cs.StationEntity:=$c.charger.station
		var $rate : Real:={Hub: 0.62; Depot: 0.5; Destination: 0.36; Street: 0.38}[$station.siteType]*(0.7+(This.u()*0.7))
		var $meter : Real:=$c.meterKWh
		var $free : Integer:=$first
		var $windows : Collection:=This.faultWindows[String($c.ID)]
		var $last : Integer:=$first
		var $day : Integer
		For ($day; $first; This.anchor; 1440)
			var $chance : Real:=$rate*((($station.siteType="Destination") && (cs.Clock.me.weekday($day)>=5)) ? 1.6 : 1)
			var $try : Integer
			For ($try; 1; 2)
				If (This.u()<$chance)
					var $start : Integer:=$day+(This.pick($starts)*60)+This.next(60)
					var $kWh : Real:=Round(8+(This.u()*This.u()*62); 3)
					var $power : Real:=($c.powerKW<=22) ? (6.4+(This.u()*8)) : ((($c.powerKW>100) ? 100 : $c.powerKW)*(0.45+(This.u()*0.4)))
					var $charge : Integer:=Int(($kWh/$power)*60)+2
					var $stop : Integer:=$start+$charge
					var $end : Integer:=$stop+((This.u()<0.35) ? This.next((($c.powerKW<=22) && ($station.siteType#"Hub")) ? 110 : 35) : This.next(6))
					var $ok : Boolean:=($start>=$free) && ($end<(This.anchor-15))
					var $f : Object
					For each ($f; $windows)
						If ($start<$f.to) && ($end>$f.from)
							$ok:=False
						End if
					End for each
					If ($ok)
						var $who : Object:=(This.u()<0.4) ? {customerID: $walkup.ID; contractID: 0; discountPct: 0} : This.pick($wheel)
						var $version : Object:=$versions[String($station.planID)+"/"+(($start<$switch) ? "1" : "2")]
						var $s : Object:={number: "S-"+String($rows.length+1; "000000"); connectorID: $c.ID; customerID: $who.customerID; contractID: $who.contractID; tariffVersionID: $version.ID; startMin: $start; chargeEndMin: $stop; endMin: $end; meterStart: Round($meter; 3); energyKWh: $kWh; channel: ($who.contractID=0) ? "Card" : ((This.u()<0.6) ? "RFID" : "App"); status: ($who.contractID=0) ? "Billed" : "Completed"; reviewNote: ""}
						var $r : Object:=cs.Rating.me.rate($s; $version; $who.discountPct)
						$s.energyAmount:=$r.energyAmount
						$s.discountAmount:=$r.discountAmount
						$s.idleAmount:=$r.idleAmount
						$s.sessionFee:=$r.sessionFee
						$s.netAmount:=$r.netAmount
						$meter+=$kWh
						$s.meterEnd:=Round($meter; 3)
						// Planted exceptions last month: lost meter data and an impossible duration.
						If ($who.contractID>0) && ($start>=$lastMonth) && ($end<$thisMonth) && ($kWh>25)
							$odd+=1
							Case of
								: ($odd=20) || ($odd=75)
									$meter+=9.4
									$s.meterEnd:=Round($meter; 3)
								: ($odd=48)
									$s.chargeEndMin:=$start+3
							End case
						End if
						var $b : Object
						For each ($b; $r.bands)
							$bands.push({row: $rows.length; label: $b.label; kWh: $b.kWh; price: $b.price; amount: $b.amount})
						End for each
						$rows.push($s)
						$free:=$end+10
						$last:=$end
					End if
				End if
			End for
		End for
		$c.meterKWh:=Round($meter; 3)
		$c.statusSinceMin:=$last  // the end of the last use or repair
		cs.Db.me.save($c)
	End for each
	This._bulk(ds.ChargingSession; $rows)
	var $ids : Object:={}
	var $e : Object
	For each ($e; ds.ChargingSession.all().toCollection("ID,number"))
		$ids[$e.number]:=$e.ID
	End for each
	For each ($b; $bands)
		$b.sessionID:=$ids[$rows[$b.row].number]
		OB REMOVE($b; "row")
	End for each
	This._bulk(ds.SessionBand; $bands)
	This._make(ds.Counter; {key: "session"; value: $rows.length})

// Monthly supplier bills for the completed months of the history.
Function _energy()
	var $suppliers : Collection:=[]
	var $r : Collection
	For each ($r; [["WPR"; "Westerly Power"]; ["GRN"; "Granite Grid Supply"]; ["TDL"; "Tidal Direct"]])
		$suppliers.push(This._make(ds.Supplier; {code: $r[0]; name: $r[1]}))
	End for each
	var $m : Integer
	For ($m; -4; -1)
		var $from : Integer:=cs.Clock.me.monthStart(This.anchor; $m)
		var $to : Integer:=cs.Clock.me.monthStart(This.anchor; $m+1)
		If ($from>=(cs.Clock.me.dayStart(This.anchor)-(This.historyDays*1440)))
			var $n : Integer:=0
			var $s : cs.StationEntity
			For each ($s; ds.Station.all().orderBy("code"))
				$n+=1
				var $kWh : Real:=cs.Energy.me.delivered($s.ID; $from; $to)
				If ($kWh>0)
					// Two of last month's bills overstate the energy by far more than normal losses.
					var $over : Real:=(($m=(-1)) && (($s.code="LAU") || ($s.code="KIN"))) ? 1.17 : (1.02+(This.u()*0.04))
					var $supplier : cs.SupplierEntity:=$suppliers[($n%3)]
					var $rate : Real:=Round(0.198+(This.u()*0.03); 4)
					var $standing : Real:={Hub: 88; Depot: 52; Destination: 34; Street: 21}[$s.siteType]
					var $billed : Real:=Round($kWh*$over; 1)
					This._make(ds.EnergyPurchase; {reference: $supplier.code+"-"+$s.code+"-"+String(($from\1440); "0000"); stationID: $s.ID; supplierID: $supplier.ID; periodFromMin: $from; periodToMin: $to; billedKWh: $billed; unitRate: $rate; standingCharge: $standing; amount: Round(($billed*$rate)+$standing; 2); status: ($m=(-1)) ? "Received" : "Approved"; remark: ""; decidedMin: ($m=(-1)) ? 0 : ($to+(9*1440))})
				End if
			End for each
		End if
	End for

// Past months are billed through the real service. Last month is left for the user to bill.
Function _bills()
	var $m : Integer
	For ($m; -4; -2)
		var $from : Integer:=cs.Clock.me.monthStart(This.anchor; $m)
		If ($from>=(cs.Clock.me.dayStart(This.anchor)-(This.historyDays*1440)))
			var $to : Integer:=cs.Clock.me.monthStart(This.anchor; $m+1)
			var $run : Object:=cs.Billing.me.run($from; $to; $to+(2*1440)+540; "history")
			If (Not($run.success))
				throw(1013; "Sample billing failed: "+String($run.message))
			End if
		End if
	End for
	var $i : cs.InvoiceEntity
	For each ($i; ds.Invoice.query("kind = :1 and status = :2"; "Invoice"; "Issued").orderBy("number"))
		var $paid : Integer:=$i.issuedMin+((7+This.next(24))*1440)
		// Most are paid; Blue Door Taxis and Lantern Hotels are slow with the latest bill.
		If ($paid<This.anchor) && Not(($i.periodFromMin=cs.Clock.me.monthStart(This.anchor; -2)) && (($i.customer.name="Blue Door@") || ($i.customer.name="Lantern@")))
			cs.Billing.me.pay($i; $i.totalAmount; "Bank transfer"; $paid; "history")
		End if
	End for each

// The present: cars charging now, open faults, today's visits and preventive work.
Function _today()
	var $now : Integer:=This.anchor
	var $connectors : cs.ConnectorSelection:=ds.Connector.all().orderBy("code")
	var $people : cs.CustomerSelection:=ds.Customer.all().orderBy("code")
	var $code : Text
	// Open faults. The first is the subject of the guided tour.
	var $r : Collection
	For each ($r; [["BOD-1A"; "E203"; "Critical"; "Rectifier module over-temperature"; 95]; ["TRU-2A"; "E302"; "Minor"; "Cable retractor jammed"; 2600]; ["NQY-1A"; "E101"; "Major"; "Charger offline: no contact with back office"; 3300]; ["TOR-2B"; "E104"; "Minor"; "Payment terminal declines every card"; 1500]; ["BAR-1B"; "E305"; "Major"; "Connector latch broken"; 700]; ["EXE-2B"; "E207"; "Major"; "Output power limited to half"; 420]])
		var $c : cs.ConnectorEntity:=ds.Connector.query("code = :1"; $r[0]).first()
		// Drop a recent session's shadow: the fault starts after the connector's last recorded use.
		var $last : Integer:=Num($c.sessions.max("endMin"))
		var $at : Integer:=(($now-$r[4])>$last) ? ($now-$r[4]) : ($last+5)
		var $done : Object:=cs.Dispatch.me.reportFault($c; $r[1]; $r[2]; $r[3]; "Telemetry"; $at; "telemetry")
		If (Not($done.success))
			throw(1014; "Sample fault refused: "+String($done.message))
		End if
	End for each
	// Three of them already have a visit; preventive inspections fill the rest of the week.
	For each ($code; ["NQY-1A"; "BAR-1B"; "TOR-2B"])
		This._book(ds.WorkOrder.query("status = :1 and fault.connector.code = :2"; "Open"; $code).first(); $now)
	End for each
	var $skill : cs.SkillEntity:=ds.Skill.query("code = :1"; "INSP").first()
	var $n : Integer:=0
	For each ($code; ["PLY"; "EXQ"; "TIV"; "SAL"; "NEW"; "OKE"; "LIS"; "EXM"])
		var $w : cs.WorkOrderEntity:=This._make(ds.WorkOrder; {number: "WO-"+String(cs.Db.me.nextNumber("workorder"); "00000"); stationID: ds.Station.query("code = :1"; $code).first().ID; skillID: $skill.ID; kind: "Preventive"; title: "Annual electrical inspection"; priority: 3; status: "Open"; raisedMin: $now-(6*1440); dueMin: cs.Clock.me.dayStart($now)+((6+$n)*1440); estimateMin: 90})
		cs.Audit.me.log("WorkOrder"; $w.ID; "Raised"; "Yearly inspection plan"; $w.raisedMin; "planner")
		If ($n<6)
			This._book($w; $now+(($n\3)*1440))
		End if
		$n+=1
	End for each
	cs.Network.me.withdraw(ds.Connector.query("code = :1"; "ILF-2A").first(); "Harbour resurfacing until further notice"; $now-900; "planner")
	// Sessions in progress.
	var $i : Integer:=0
	For each ($code; ["EXE-1A"; "EXE-1B"; "PLY-1A"; "PLY-2A"; "LAU-1B"; "BOD-2A"; "RED-1A"; "NEW-1A"; "NEW-3B"; "FAL-1A"; "TRU-1A"; "AUS-1A"; "TIV-2A"; "TOT-1B"; "PLB-2A"; "WAD-1A"; "BAR-3A"; "SAL-1A"])
		var $free : cs.ConnectorEntity:=ds.Connector.query("code = :1"; $code).first()
		var $who : cs.CustomerEntity:=$people[(($i*3)%16)]  // never Kestrel, whose contract has lapsed
		var $from : Integer:=$now-(4+This.next(9))
		If ($free.status="Available")
			var $s : Object:=cs.SessionService.me.start($free; $who; ($who.kind="Walk-up") ? "Card" : "App"; $from; "driver")
			If (Not($s.success))
				throw(1015; "Sample session refused: "+String($s.message))
			End if
		End if
		$i+=1
	End for each

Function _book($w : cs.WorkOrderEntity; $after : Integer)
	var $slot : Object:=cs.Dispatch.me.suggest($w; $after)
	If ($slot#Null)
		cs.Dispatch.me.schedule($w; ds.Technician.get($slot.technicianID); $slot.startMin; This.anchor; "planner")
	End if
