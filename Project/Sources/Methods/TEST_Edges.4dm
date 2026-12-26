// Search, preferences, API parsing with saved real responses, documents and pictures.
#DECLARE($r : Object; $now : Integer)
var $find : cs.SearchService:=cs.SearchService.me
var $x : Object
$x:=$find.run({kind: "Sessions"; text: ""})
TEST_Check($r; "search: total is complete although the list is capped"; ($x.total=ds.ChargingSession.all().length) && ($x.rows.length=2000); String($x.total))
var $st : cs.StationEntity:=ds.Station.query("code = :1"; "EXE").first()
$x:=$find.run({kind: "Sessions"; text: "blue door"; stationID: $st.ID; status: "Billed"; fromMin: $now-(90*1440); toMin: $now; minAmount: 5; maxAmount: 20})
var $n : Integer:=ds.ChargingSession.query("customer.name = :1 and connector.charger.stationID = :2 and status = :3 and startMin >= :4 and startMin < :5 and netAmount >= 5 and netAmount <= 20"; "Blue Door@"; $st.ID; "Billed"; $now-(90*1440); $now).length
TEST_Check($r; "search: seven combined criteria match a direct query"; ($x.total=$n) && ($n>0); String($x.total)+"/"+String($n))
TEST_Check($r; "search: a work order number finds its order"; $find.run({kind: "Everything"; text: "WO-00062"}).rows.query("kind = :1"; "Work order").length=1; "")
TEST_Check($r; "search: a typed wildcard is not one"; $find.run({kind: "Customers"; text: "@"}).total=ds.Customer.all().length; "")
TEST_Check($r; "search: nothing found is an empty list"; $find.run({kind: "Everything"; text: "zzz-none"}).total=0; "")
var $w : Object:={from: cs.Clock.me.dayStart($now)-(30*1440); to: cs.Clock.me.dayStart($now)}
var $cells : Collection:=cs.Network.me.heatmap(0; $w.from; $w.to)
var $cell : Integer:=$cells.indexOf($cells.max())
$x:=$find.run({kind: "Sessions"; fromMin: $w.from; toMin: $w.to; weekday: $cell\24; hour: $cell%24})
TEST_Check($r; "drill-down: the busiest hour has sessions behind it"; $x.total>20; String($x.total))
TEST_Check($r; "export: formulas and quotes are neutralised"; Position("\"'=SUM(\"\"x\"\")\""; $find.csv([{kind: "K"; title: "=SUM(\"x\")"; detail: ""; status: ""; when: ""; amount: ""}]))>0; "")
// ---- preferences
cs.Prefs.me.set("theme"; "Moorland")
cs.Prefs.me.remember("history"; "one"; 2)
cs.Prefs.me.remember("history"; "two"; 2)
cs.Prefs.me.remember("history"; "one"; 2)
cs.Prefs.me.remember("history"; "three"; 2)
cs.Prefs.me.use(cs.Prefs.me.file)  // forget the copy in memory
TEST_Check($r; "preferences: read back from the file"; cs.Prefs.me.data().theme="Moorland"; "")
TEST_Check($r; "preferences: history is recent-first, unique, capped"; cs.Prefs.me.data().history.join(",")="three,one"; cs.Prefs.me.data().history.join(","))
cs.Prefs.me.file.setText("{broken")
cs.Prefs.me.use(cs.Prefs.me.file)
TEST_Check($r; "preferences: a damaged file falls back to defaults"; cs.Prefs.me.data().theme="Tideline"; "")
// ---- feeds: real responses saved in Resources/fixtures
var $f : cs.Feeds:=cs.Feeds.me
var $dir : 4D.Folder:=Folder("/RESOURCES/fixtures")
var $rows : Collection:=$f.parseMarket($f.parse($dir.file("elexon_mid.json").getText()))
TEST_Check($r; "feeds: Elexon prices on half-hour slots"; ($rows.length>10) && ($rows.every(Formula(($1.value.slotMin%30)=0))); String($rows.length))
var $first : Integer:=$rows[0].slotMin
$rows:=$f.parseCarbon($f.parse($dir.file("carbon_sw.json").getText()))
TEST_Check($r; "feeds: carbon forecast"; ($rows.length>40) && ($rows[1].slotMin=($rows[0].slotMin+30)) && ($rows[0].intensity>=0); String($rows.length))
$rows:=$f.parseWeather($f.parse($dir.file("open_meteo.json").getText()))
TEST_Check($r; "feeds: hourly weather"; ($rows.length>=24) && ($rows[1].hourMin=($rows[0].hourMin+60)); String($rows.length))
$rows:=$f.parseChargers($f.parse($dir.file("overpass_chargers.json").getText()))
TEST_Check($r; "feeds: OpenStreetMap points and areas"; ($rows.length=460) && ($rows.query("osmRef = :1"; "way/@").length>0); String($rows.length))
TEST_Check($r; "feeds: unexpected shapes give no rows"; ($f.parseMarket({data: "x"}).length=0) && ($f.parseCarbon({data: []}).length=0) && ($f.parseWeather({}).length=0) && ($f.parseChargers({elements: [{type: "node"}]}).length=0); "")
var $url : Text:="https://example.invalid/none"
$x:=$f._store(ds.PublicCharger; $rows; $url)
TEST_Check($r; "feeds: storing replaces rather than adds"; ($x.success) && ($f._store(ds.PublicCharger; $rows; $url).success) && (ds.PublicCharger.all().length=460); String(ds.PublicCharger.all().length))
$x:=$f._store(ds.PublicCharger; [{osmRef: "node/1"; lat: 50; lon: -4}; Null]; $url)
TEST_Check($r; "feeds: a failed update keeps the stored copy"; Not($x.success) && (ds.PublicCharger.all().length=460); String(ds.PublicCharger.all().length))
var $held : 4D.Signal:=New signal("held")
var $free : 4D.Signal:=New signal("free")
CALL WORKER("feedlocker"; "TEST_Lock"; "PublicCharger"; ds.PublicCharger.all().orderBy("ID asc").first().ID; $held; $free)
$held.wait(10)
$x:=$f._store(ds.PublicCharger; $rows; $url)
TEST_Check($r; "feeds: a record in use elsewhere keeps the whole stored copy"; $held.ok && Not($x.success) && (ds.PublicCharger.all().length=460); String($x.message))
$free.trigger()
$x:=$f.fetch($url)
TEST_Check($r; "feeds: an unreachable host is reported, not raised"; Not($x.success) && ($x.message#""); String($x.message))
// ---- documents
var $d : cs.Documents:=cs.Documents.me
var $i : cs.InvoiceEntity:=ds.Invoice.query("kind = :1"; "Invoice").orderBy("totalAmount desc").first()
var $doc : Object:=$d.invoice($i)
var $text : Text:=JSON Stringify($doc.rows.extract("kind"; "kind"; "c5"; "c5"; "c1"; "c1"))
TEST_Check($r; "documents: the invoice prints its stored total"; Position(cs.Money.me.text($i.totalAmount); $text)>0; cs.Money.me.text($i.totalAmount))
var $pages : Collection:=$d.paginate($doc)
var $lost : Integer:=$doc.rows.length
var $page : Variant
For each ($page; $pages)
	$lost-=((Value type($page)=Is collection) ? $page.length : $page.rows.length)
End for each
TEST_Check($r; "documents: a long invoice spans pages without losing rows"; ($pages.length>1) && ($lost<=0); String($pages.length)+" pages")
TEST_Check($r; "documents: five types have content"; ($d.workOrder(ds.WorkOrder.query("status = :1"; "Completed").first()).rows.length>5) && ($d.energyReport(cs.Clock.me.monthStart($now; -1); cs.Clock.me.monthStart($now; 0)).rows.length>20) && ($d.performanceReport($w.from; $w.to).rows.length>20) && ($d.tariffSheet(ds.TariffVersion.all().first()).rows.length>5); "")
// ---- pictures
var $t : Object:=cs.Theme.me.tokens("Tideline"; "Theme"; False)
var $g : cs.Svg:=cs.Svg.me
var $drawn : Collection:=[]
var $picture : Picture
$picture:=$g.heatmap($cells; 568; 272; $t)
$drawn.push({name: "heat map"; source: $g.source; marks: 168; id: "id=\"h_"})
$picture:=$g.map({width: 880; height: 696; zoom: 1; cx: 500; cy: 373}; cs.NetworkPage.new({tokens: Null}).stationRows(); "Status"; 0; ds.PublicCharger.all().toCollection("lat,lon"); True; $t)
$drawn.push({name: "map"; source: $g.source; marks: 30; id: "id=\"s_"})
$picture:=$g.board(cs.Clock.me.dayStart($now); $now; Null; []; $t)
$drawn.push({name: "board"; source: $g.source; marks: 6; id: "id=\"t_"})
$picture:=$g.tariff(cs.Rating.me.grid(ds.TariffVersion.all().first().ID); 426; 306; $t)
$drawn.push({name: "tariff"; source: $g.source; marks: 0; id: ""})
$picture:=$g.series([{atMin: 0; value: -5}; {atMin: 30; value: 80}]; 592; 194; 10; "a & b"; $t)
$drawn.push({name: "series"; source: $g.source; marks: 0; id: ""})
$picture:=$g.series([]; 592; 194; 10; "none"; $t)
$drawn.push({name: "empty series"; source: $g.source; marks: 0; id: ""})
var $o : Object
For each ($o; $drawn)
	var $xml : Text:=$o.source
	var $root : Text:=DOM Parse XML variable($xml)
	var $valid : Boolean:=(OK=1)
	If ($valid)
		DOM CLOSE XML($root)
	End if
	var $marks : Integer:=($o.id="") ? 0 : (Split string($o.source; $o.id).length-1)
	TEST_Check($r; "pictures: "+$o.name+" is well-formed with every clickable mark"; $valid && ($marks>=$o.marks) && (Position("NaN"; $o.source)=0); String($marks))
End for each
TEST_Check($r; "pictures: text is escaped"; cs.Svg.me.esc("<a & b>")="&lt;a &amp; b&gt;"; cs.Svg.me.esc("<a & b>"))
TEST_Check($r; "tour: nine steps, its fault is present"; (cs.Tour.me.steps().length=9) && (cs.Tour.me.order()#Null); "")
