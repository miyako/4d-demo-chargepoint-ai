// Evidence run in the full 4D application: live API calls, sample PDFs and screenshots of the running forms.
// Scripts/capture.sh starts it with its own data file.
If (Current process name#"capture")
	var $id : Integer:=New process("DEV_Capture"; 0; "capture"; *)
	return
End if
ON ERR CALL("DEV_OnError")
SET MENU BAR(1)
var $shots : 4D.Folder:=Folder("/PACKAGE/docs/screenshots")
$shots.create()
var $pdfs : 4D.Folder:=Folder("/PACKAGE/docs/samples")
$pdfs.create()
var $prefs : 4D.File:=Folder(fk logs folder).file("capture-preferences.json")
If ($prefs.exists)
	$prefs.delete()
End if
cs.Prefs.me.use($prefs)
var $now : Integer:=cs.Clock.me.now()
cs.Seeder.new($now).run()

var $feeds : cs.Feeds:=cs.Feeds.me
var $api : Object:={ranAt: Timestamp; market: $feeds.refreshMarket($now); carbon: $feeds.refreshCarbon($now); weather: $feeds.refreshWeather(); chargers: $feeds.refreshChargers()}
File("/PACKAGE/Evidence/api-run.json").setText(JSON Stringify($api; *))

var $docs : cs.Documents:=cs.Documents.me
var $from : Integer:=cs.Clock.me.monthStart($now; -1)
var $to : Integer:=cs.Clock.me.monthStart($now; 0)
var $today : Integer:=cs.Clock.me.dayStart($now)
var $out : Object:={}
$out.invoice:=$docs.toPDF($docs.invoice(ds.Invoice.query("customer.name = :1 and kind = :2"; "Sandpiper@"; "Invoice").orderBy("issuedMin desc").first()); $pdfs.file("invoice.pdf"))
$out.workOrder:=$docs.toPDF($docs.workOrder(ds.WorkOrder.query("status = :1 and fault.severity = :2"; "Completed"; "Critical").first()); $pdfs.file("work-order.pdf"))
$out.energyReport:=$docs.toPDF($docs.energyReport($from; $to); $pdfs.file("energy-billing-report.pdf"))
$out.performance:=$docs.toPDF($docs.performanceReport($today-(30*1440); $today); $pdfs.file("station-performance.pdf"))
$out.tariffSheet:=$docs.toPDF($docs.tariffSheet(cs.TariffService.me.versionAt(ds.TariffPlan.query("code = :1"; "RAPID").first().ID; $now)); $pdfs.file("tariff-sheet.pdf"))
var $key : Text
For each ($key; $out)
	OB REMOVE($out[$key]; "path")  // evidence is published; keep local paths out of it
End for each
var $width; $height : Integer
PICTURE PROPERTIES(cs.Svg.me.heatmap(cs.Network.me.heatmap(0; $today-(30*1440); $today); 568; 272; cs.Theme.me.tokens("Tideline"; "Theme"; False)); $width; $height)
$out.renderedHeatMap:={width: $width; height: $height}
File("/PACKAGE/Evidence/pdf-run.json").setText(JSON Stringify($out; *))

var $shell : cs.Shell:=cs.Shell.new()
$shell.user:="controller"  // no login name in published pictures
$shell.capture:=cs.Capture.new($shots)
var $window : Integer:=Open form window("Shell"; Plain form window; 40; 60)
SET WINDOW TITLE("ChargePoint"; $window)
DIALOG("Shell"; $shell)
CLOSE WINDOW($window)
QUIT 4D
