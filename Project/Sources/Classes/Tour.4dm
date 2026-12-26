// The guided tour works on real records through the same page functions as the buttons.
singleton Class constructor()

Function steps() : Collection
	return JSON Parse(File("/RESOURCES/tour.json").getText())

// The subject of steps 1–3: the critical fault at Bodmin Moor Hub.
Function order() : cs.WorkOrderEntity
	return ds.WorkOrder.query("fault.connector.code = :1 and fault.code = :2"; "BOD-1A"; "E203").orderBy("raisedMin desc").first()

Function enter($s : cs.Shell; $step : Integer)
	var $w : cs.WorkOrderEntity:=This.order()
	Case of
		: ($step=0)
			$s.go(1)
		: ($step=1) || ($step=2)
			If ($w#Null)
				$s.dis.choose($w.ID)
			End if
			$s.go(4)
		: ($step=3)
			$s.tar.planID:=ds.TariffPlan.query("code = :1"; "RAPID").first().ID
			$s.tar.versionID:=0
			$s.go(3)
		: ($step=4)
			$s.perf.stationID:=0
			$s.go(2)
		: ($step=5)
			$s.ene.ddMonth.index:=0
			$s.go(6)
		: ($step=6) || ($step=7)
			$s.bil.ddMonth.index:=0
			$s.go(5)
		: ($step=8)
			$s.go(1)
	End case

// The first session held only because Kestrel's contract had lapsed; one with a bad meter reading stays held.
Function lapsed($held : Collection) : Object
	return $held.query("customer = :1 and why = :2"; "Kestrel@"; "Contract@").first()

Function act($s : cs.Shell; $step : Integer)
	var $w : cs.WorkOrderEntity:=This.order()
	Case of
		: ($step=0)
			var $bod : cs.StationEntity:=ds.Station.query("code = :1"; "BOD").first()
			$s.net.choose($bod.ID)
		: (($step=1) || ($step=2)) && ($w=Null)
			$s.dis.message:="The tour's fault is not in this data. Reset the demonstration data in Settings."
		: ($step=1)
			$s.dis.best()
		: ($step=2)
			This.repair($s; $w)
		: ($step=3)
			This.reprice($s)
		: ($step=4)
			$s.perf.drillHour($s.perf.cells.indexOf($s.perf.cells.max()))
		: ($step=5)
			var $row : Object:=$s.ene.rows.query("station = :1"; "Launceston@").first()
			If ($row#Null)
				$s.ene.purchaseID:=$row.id
				$s.ene.decide("Disputed"; "Billed energy is 17 % above the station meters; please check the import reading.")
			End if
		: ($step=6)
			var $held : Object:=This.lapsed($s.bil.held)
			If ($held=Null)
				$s.bil.message:="These sessions have already been released."
			Else
				$s.bil.releaseAll($s.bil.alike($held); "Customer confirmed renewal on the same terms")
			End if
		: ($step=7)
			$s.bil.runMonth()
	End case

// The visit is recorded at its planned times, so the tour does not have to wait for them.
Function repair($s : cs.Shell; $w : cs.WorkOrderEntity)
	If ($w.status="Open")
		$s.dis.message:="Plan the visit first: go back one step."
		return
	End if
	If ($w.status="Scheduled")
		cs.Dispatch.me.arrive($w; $w.plannedStartMin; $s.dis.actor())
	End if
	If ($w.status="On site")
		$s.dis.finish(cs.Dispatch.me.complete($w; "Rectifier module replaced, cooling fan cleaned, test charge at 150 kW passed"; $w.plannedEndMin; $s.dis.actor()); "Completed. BOD-1A is available again; its fault is resolved.")
	End if

Function reprice($s : cs.Shell)
	$s.tar.clicked("btn_draft")
	var $peak : cs.TariffBandEntity:=ds.TariffBand.query("versionID = :1 and label = :2"; $s.tar.versionID; "Peak").first()
	If ($peak#Null) && ($s.tar.current().status="Draft")
		$s.tar.bandID:=$peak.ID
		$s.tar.fromHour:=$peak.fromHour
		$s.tar.toHour:=$peak.toHour
		$s.tar.pence:=69
		$s.tar.clicked("btn_setband")
	End if
	$s.tar.simulate()
	$s.tar.message:="Draft with peak at 69.0p simulated. Publish it from a future date, or leave it as a draft."
