// Versioned prices and the simulator that replays history against them.
property planID; versionID; bandID; fromHour; toHour; grace : Integer
property plan; version; band; ddLookback; resultItem; customer : Object
property plans; versions; bands; result; customers : Collection
property clockTitle; simNote : Text
property sessionFee; idleFee; pence; elasticity : Real
property clock; simPic : Picture

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.planID:=0
	This.versionID:=0
	This.bandID:=0
	This.elasticity:=-0.4
	This.clearSimulation()

Function start()
	This.ddLookback:=This.drop(This.periods(); "Last 30 days")

Function clearSimulation()
	This.result:=[]
	This.customers:=[]
	This.simPic:=cs.Svg.me.picture(446; 180; "")
	This.simNote:="Choose a version, then Simulate. Recorded data is only read."

Function load()
	var $now : Integer:=This.now()
	var $rows : Collection:=[]
	var $p : cs.TariffPlanEntity
	For each ($p; ds.TariffPlan.all().orderBy("name"))
		var $grid : Object:=cs.Rating.me.grid(cs.TariffService.me.versionAt($p.ID; $now).ID)
		$rows.push({id: $p.ID; name: $p.name; stations: $p.stations.length; price: cs.Money.me.pence($grid[cs.Clock.me.dayKind($now)][cs.Clock.me.hour($now)].price)})
	End for each
	This.plans:=$rows
	If (This.planID=0) || (ds.TariffPlan.get(This.planID)=Null)
		This.planID:=ds.TariffPlan.query("code = :1"; "RAPID").first().ID
		This.versionID:=0
	End if
	This.select("lb_plans"; $rows; "id"; This.planID)
	This.loadVersions()

Function loadVersions()
	var $rows : Collection:=[]
	var $v : cs.TariffVersionEntity
	For each ($v; ds.TariffVersion.query("planID = :1"; This.planID).orderBy("version desc"))
		$rows.push({id: $v.ID; version: $v.version; state: cs.TariffService.me.state($v; This.now()); from: ($v.status="Draft") ? "not published" : cs.Clock.me.longDay($v.validFromMin)})
	End for each
	This.versions:=$rows
	If ($rows.extract("id").indexOf(This.versionID)<0)
		This.versionID:=$rows[0].id
	End if
	This.select("lb_versions"; $rows; "id"; This.versionID)
	This.loadVersion()

Function current() : cs.TariffVersionEntity
	return ds.TariffVersion.get(This.versionID)

Function loadVersion()
	var $v : cs.TariffVersionEntity:=This.current()
	var $rows : Collection:=[]
	var $b : cs.TariffBandEntity
	For each ($b; ds.TariffBand.query("versionID = :1"; $v.ID).orderBy("dayKind, fromHour"))
		$rows.push({id: $b.ID; dayKind: $b.dayKind; label: $b.label; hours: String($b.fromHour; "00")+":00–"+String($b.toHour; "00")+":00"; price: cs.Money.me.pence($b.pricePerKWh)})
	End for each
	This.bands:=$rows
	This.sessionFee:=$v.sessionFee
	This.idleFee:=$v.idleFeePerMin
	This.grace:=$v.idleGraceMin
	This.clockTitle:=$v.plan.name+", version "+String($v.version)+" · "+cs.TariffService.me.state($v; This.now())+" · net of VAT"
	This.clock:=cs.Svg.me.tariff(cs.Rating.me.grid($v.ID); 426; 306; This.tokens())
	var $draft : Boolean:=($v.status="Draft")
	var $n : Text
	For each ($n; ["btn_publish"; "btn_setband"; "btn_setfees"])
		OBJECT SET ENABLED(*; $n; $draft)
	End for each
	For each ($n; ["in_fee0"; "in_fee1"; "in_fee2"; "in_bfrom"; "in_bto"; "in_bprice"])
		OBJECT SET ENTERABLE(*; $n; $draft)
	End for each
	var $row : Object:=$rows.find(Formula($1.value.id=$2); This.bandID)
	This.pickBand(($row=Null) ? $rows[0].id : This.bandID)

Function pickBand($id : Integer)
	This.bandID:=$id
	var $b : cs.TariffBandEntity:=ds.TariffBand.get($id)
	This.fromHour:=$b.fromHour
	This.toHour:=$b.toHour
	This.pence:=Round($b.pricePerKWh*100; 2)
	This.select("lb_bands"; This.bands; "id"; $id)

Function simulate()
	var $w : Object:=This.window(This.choice(This.ddLookback))
	var $v : cs.TariffVersionEntity:=This.current()
	If (This.elasticity>0) || (This.elasticity<(-3))
		This.message:="Elasticity runs from −3 to 0."
		return
	End if
	var $r : Object:=cs.Simulator.me.run({planID: This.planID; fromMin: $w.from; toMin: $w.to; bands: ds.TariffBand.query("versionID = :1"; $v.ID).toCollection("dayKind,fromHour,toHour,label,pricePerKWh"); idleFeePerMin: $v.idleFeePerMin; idleGraceMin: $v.idleGraceMin; sessionFee: $v.sessionFee; elasticity: This.elasticity})
	var $m : cs.Money:=cs.Money.me
	This.result:=[{what: "Energy, kWh"; before: String(Round($r.kWh; 0); "###,##0"); after: String(Round($r.newKWh; 0); "###,##0"); change: This.percent($r.kWh; $r.newKWh)}; {what: "Net revenue"; before: $m.whole($r.revenue); after: $m.whole($r.newRevenue); change: This.percent($r.revenue; $r.newRevenue)}; {what: "Energy cost"; before: $m.whole($r.kWh*$r.unitCost); after: $m.whole($r.newKWh*$r.unitCost); change: This.percent($r.kWh; $r.newKWh)}; {what: "Margin after energy"; before: $m.whole($r.margin); after: $m.whole($r.newMargin); change: This.percent($r.margin; $r.newMargin)}; {what: "Average price per kWh"; before: $m.pence($r.revenue/$r.kWh); after: $m.pence($r.newRevenue/$r.newKWh); change: This.percent($r.revenue/$r.kWh; $r.newRevenue/$r.newKWh)}]
	var $c : Object
	For each ($c; $r.customers)
		$c.beforeText:=$m.text($c.before)
		$c.afterText:=$m.text($c.after)
		$c.changeText:=(($c.change>0) ? "+" : "")+$m.text($c.change)
	End for each
	This.customers:=$r.customers
	This.simPic:=cs.Svg.me.simulation($r.hours; 446; 180; This.tokens())
	This.simNote:=String($r.sessions)+" sessions replayed. The reaction of drivers is an assumption, not a forecast; energy cost is the latest supplier cost per delivered kWh."

Function percent($a : Real; $b : Real) : Text
	If ($a=0)
		return "—"
	End if
	var $p : Real:=Round((($b-$a)/Abs($a))*100; 1)
	return (($p>0) ? "+" : "")+String($p; "##0.0;-##0.0;0.0")+" %"

Function clicked($name : Text)
	var $v : cs.TariffVersionEntity:=This.current()
	var $r : Object
	Case of
		: ($name="btn_draft")
			$r:=cs.TariffService.me.newDraft(ds.TariffPlan.get(This.planID); This.now(); This.actor())
			If ($r.success)
				This.versionID:=$r.versionID
				This.loadVersions()
			End if
			This.report($r; ($r.existing=True) ? "This plan already has an open draft." : "Draft opened as a copy of the version in force. Change prices, simulate, then publish.")
		: ($name="btn_setband")
			$r:=cs.TariffService.me.setBand(ds.TariffBand.get(This.bandID); This.fromHour; This.toHour; This.pence/100; This.actor())
			This.loadVersion()
			var $gaps : Collection:=cs.TariffService.me.coverageProblems($v)
			This.report($r; "Band saved."+(($gaps.length>0) ? (" Before publishing: "+$gaps.slice(0; 3).join(" ")) : ""))
		: ($name="btn_setfees")
			$v.sessionFee:=Round(This.sessionFee; 2)
			$v.idleFeePerMin:=Round(This.idleFee; 3)
			$v.idleGraceMin:=This.grace
			If (This.sessionFee<0) || (This.idleFee<0) || (This.grace<0)
				This.message:="Fees and free minutes cannot be negative."
			Else
				$r:=$v.save()
				This.report({success: $r.success; message: String($r.statusText)}; "Fees saved.")
			End if
		: ($name="btn_publish")
			var $ask : cs.Ask:=cs.Ask.new("Publish version "+String($v.version); "A published version cannot be edited. It applies from midnight on this day to sessions that start after it."; [{label: "First day"; text: String(Current date+7; Internal date short)}])
			If ($ask.show())
				$r:=cs.TariffService.me.publish($v; cs.Clock.me.at(Date($ask.answer(0)); 0; 0); This.now(); This.actor())
				This.loadVersions()
				This.report($r; "Published. The earlier version stays in force until then.")
			End if
		: ($name="btn_sim")
			This.simulate()
		: ($name="btn_tarprev")
			cs.Documents.me.preview(cs.Documents.me.tariffSheet($v))
		: ($name="btn_tarpdf")
			This.savePDF(cs.Documents.me.tariffSheet($v); "Tariff "+$v.plan.code+" v"+String($v.version)+".pdf")
	End case

Function selected($name : Text)
	Case of
		: ($name="lb_plans") && (This.plan#Null)
			This.planID:=This.plan.id
			This.versionID:=0
			This.message:=""
			This.clearSimulation()
			This.loadVersions()
		: ($name="lb_versions") && (This.version#Null)
			This.versionID:=This.version.id
			This.message:=""
			This.clearSimulation()
			This.loadVersion()
		: ($name="lb_bands") && (This.band#Null)
			This.pickBand(This.band.id)
	End case
