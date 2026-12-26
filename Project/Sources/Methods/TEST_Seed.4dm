// Integrity of the synthetic data, checked record by record.
#DECLARE($r : Object; $now : Integer)
TEST_Check($r; "seed: 30 stations, 136 connectors"; (ds.Station.all().length=30) && (ds.Connector.all().length=136); String(ds.Connector.all().length))
TEST_Check($r; "seed: running again changes nothing"; cs.Seeder.new($now).run().skipped=True; "")
var $n : Text
var $orphans : Collection:=[]
var $pairs : Collection:=[["Charger"; "station"]; ["Connector"; "charger"]; ["ChargingSession"; "connector"]; ["ChargingSession"; "customer"]; ["ChargingSession"; "tariffVersion"]; ["SessionBand"; "session"]; ["Fault"; "connector"]; ["WorkOrder"; "station"]; ["WorkOrder"; "skill"]; ["Contract"; "customer"]; ["Invoice"; "customer"]; ["InvoiceLine"; "invoice"]; ["InvoiceSession"; "session"]; ["EnergyPurchase"; "station"]; ["Payment"; "invoice"]]
var $p : Collection
For each ($p; $pairs)
	If (ds[$p[0]].query($p[1]+" = null").length>0)
		$orphans.push($p.join("."))
	End if
End for each
TEST_Check($r; "seed: no orphan records over 15 relations"; $orphans.length=0; $orphans.join(", "))

var $last : Object:={}
var $overlaps; $meters; $sums : Integer
var $s : Object
var $bands : Object:={}
For each ($s; ds.SessionBand.all().toCollection("sessionID,kWh,amount"))
	$n:=String($s.sessionID)
	If ($bands[$n]=Null)
		$bands[$n]:={kWh: 0; amount: 0}
	End if
	$bands[$n].kWh+=$s.kWh
	$bands[$n].amount+=$s.amount
End for each
For each ($s; ds.ChargingSession.query("status # :1"; "Active").orderBy("connectorID, startMin").toCollection("ID,connectorID,startMin,endMin,meterStart,meterEnd,energyKWh,energyAmount,discountAmount,idleAmount,sessionFee,netAmount"))
	$n:=String($s.connectorID)
	If ($last[$n]#Null)
		$overlaps+=($s.startMin<$last[$n].endMin) ? 1 : 0
		$meters+=(Abs($s.meterStart-$last[$n].meterEnd)>0.002) ? 1 : 0
	End if
	$last[$n]:=$s
	var $b : Object:=$bands[String($s.ID)]
	If (Abs($b.kWh-$s.energyKWh)>0.0015) || (Abs($b.amount-$s.energyAmount)>0.005) || (Abs(((($s.energyAmount-$s.discountAmount)+$s.idleAmount)+$s.sessionFee)-$s.netAmount)>0.005)
		$sums+=1
	End if
End for each
TEST_Check($r; "seed: no two sessions overlap on a connector"; $overlaps=0; String($overlaps))
TEST_Check($r; "seed: meter readings are continuous"; $meters=0; String($meters))
TEST_Check($r; "seed: bands, fees and net agree for every session"; $sums=0; String($sums))
var $bad : Integer:=0
var $w; $o : cs.WorkOrderEntity
For each ($w; ds.WorkOrder.query("technicianID > 0"))
	$bad+=($w.technician.skills.query("skillID = :1"; $w.skillID).length=0) ? 1 : 0
	For each ($o; cs.Dispatch.me.jobs($w.technicianID; $w.plannedStartMin; $w.plannedEndMin; $w.ID))
		$bad+=1
	End for each
End for each
TEST_Check($r; "seed: every visit has a qualified, free technician"; $bad=0; String($bad))
$bad:=0
var $c : cs.ConnectorEntity
For each ($c; ds.Connector.all())
	$bad+=(($c.status="Charging")#($c.activeSession()#Null)) ? 1 : 0
	$bad+=(($c.status="Faulted")#($c.openFaults().length>0)) ? 1 : 0
End for each
TEST_Check($r; "seed: connector states match sessions and faults"; $bad=0; String($bad))
$bad:=0
var $v : cs.TariffVersionEntity
For each ($v; ds.TariffVersion.all())
	$bad+=cs.TariffService.me.coverageProblems($v).length
End for each
TEST_Check($r; "seed: all tariff versions price each hour once"; $bad=0; String($bad))
var $all : cs.ConnectorSelection:=ds.Connector.all()
var $a : Real:=cs.Network.me.availability($all.extract("ID"); $now-(30*1440); $now)
TEST_Check($r; "network: availability is a share below 100 %"; ($a>0.95) && ($a<1); String($a))
var $perf : Collection:=cs.Network.me.performance($now-(30*1440); $now)
TEST_Check($r; "network: station revenue adds up to the sessions"; Abs($perf.sum("revenue")-ds.ChargingSession.query("startMin >= :1 and startMin < :2 and status # :3"; $now-(30*1440); $now; "Active").sum("netAmount"))<0.05; String($perf.sum("revenue")))
