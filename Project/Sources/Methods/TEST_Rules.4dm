// Pure calculations: time, rating, money, tariff coverage, geography.
#DECLARE($r : Object)
var $k : cs.Clock:=cs.Clock.me
TEST_Check($r; "clock: epoch is a Monday"; ($k.weekday(0)=0) && ($k.dayKind(0)="Weekday"); "")
TEST_Check($r; "clock: 26 Dec 2026 is a Saturday"; $k.weekday($k.at(!2026-12-26!; 10; 0))=5; "")
TEST_Check($r; "clock: winter UTC equals UK time"; $k.fromISO("2026-01-15T12:00Z")=$k.at(!2026-01-15!; 12; 0); "")
TEST_Check($r; "clock: summer UTC is one hour behind UK time"; $k.fromISO("2026-07-15T12:00Z")=$k.at(!2026-07-15!; 13; 0); "")
TEST_Check($r; "clock: summer time starts 29 Mar 2026 01:00 UTC"; ($k.fromISO("2026-03-29T00:59Z")=$k.at(!2026-03-29!; 0; 59)) && ($k.fromISO("2026-03-29T01:00Z")=$k.at(!2026-03-29!; 2; 0)); "")
TEST_Check($r; "clock: UTC text round trip in July"; $k.utcISO($k.at(!2026-07-15!; 13; 0))="2026-07-15T12:00Z"; $k.utcISO($k.at(!2026-07-15!; 13; 0)))
TEST_Check($r; "clock: malformed stamp is refused"; $k.fromISO("15/07/2026")=(-1); "")
TEST_Check($r; "clock: month start crosses the year"; $k.monthStart($k.at(!2026-01-20!; 5; 0); -1)=$k.at(!2025-12-01!; 0; 0); "")

// Hand-worked rating example: Friday 15:30–16:30, 30 kWh, day 0.40 until 16:00, then peak 0.60.
var $grid : Object:=cs.Rating.me.gridOf([{dayKind: "Weekday"; fromHour: 0; toHour: 16; label: "Day"; pricePerKWh: 0.4}; {dayKind: "Weekday"; fromHour: 16; toHour: 24; label: "Peak"; pricePerKWh: 0.6}; {dayKind: "Weekend"; fromHour: 0; toHour: 24; label: "Weekend"; pricePerKWh: 0.3}])
var $friday : Integer:=$k.at(!2026-12-18!; 15; 30)
var $fees : Object:={ID: 0; sessionFee: 0.25; idleFeePerMin: 0.1; idleGraceMin: 10}
var $x : Object:=cs.Rating.me.rateWith($grid; {startMin: $friday; chargeEndMin: $friday+60; endMin: $friday+100; energyKWh: 30}; $fees; 10)
TEST_Check($r; "rating: energy split at the band boundary"; ($x.bands.length=2) && ($x.bands[0].kWh=15) && ($x.bands[1].kWh=15); JSON Stringify($x.bands))
TEST_Check($r; "rating: energy 15×0.40 + 15×0.60 = 15.00"; $x.energyAmount=15; String($x.energyAmount))
TEST_Check($r; "rating: 10 % discount on energy only"; $x.discountAmount=1.5; String($x.discountAmount))
TEST_Check($r; "rating: 40 idle minutes less 10 free = 3.00"; $x.idleAmount=3; String($x.idleAmount))
TEST_Check($r; "rating: net 15.00 − 1.50 + 3.00 + 0.25 = 16.75"; $x.netAmount=16.75; String($x.netAmount))
$x:=cs.Rating.me.rateWith($grid; {startMin: $k.at(!2026-12-18!; 23; 30); chargeEndMin: $k.at(!2026-12-19!; 0; 30); endMin: $k.at(!2026-12-19!; 0; 35); energyKWh: 10}; $fees; 0)
TEST_Check($r; "rating: Friday night into Saturday changes day kind"; ($x.bands.length=2) && ($x.bands[1].label="Weekend") && ($x.energyAmount=4.5); JSON Stringify($x.bands))
TEST_Check($r; "rating: idle time inside the grace period is free"; $x.idleAmount=0; "")
$x:=cs.Rating.me.rateWith($grid; {startMin: $friday; chargeEndMin: $friday+47; endMin: $friday+47; energyKWh: 9.997}; $fees; 0)
TEST_Check($r; "rating: band energy adds up to the session"; Round($x.bands.sum("kWh"); 3)=9.997; String($x.bands.sum("kWh")))
var $refused : Boolean:=False
Try
	$x:=cs.Rating.me.rateWith(cs.Rating.me.gridOf([]); {startMin: $friday; chargeEndMin: $friday+10; endMin: $friday+10; energyKWh: 1}; $fees; 0)
Catch
	$refused:=(Last errors[0].errCode=1101)
End try
TEST_Check($r; "rating: an hour without a price is refused"; $refused; "")
TEST_Check($r; "money: two decimals and sign"; (cs.Money.me.text(1234.5)="£1,234.50") && (cs.Money.me.text(-3)="−£3.00"); cs.Money.me.text(1234.5)+" "+cs.Money.me.text(-3))
var $km : Real:=cs.Geo.me.km(50.263; -5.051; 50.722; -3.533)
TEST_Check($r; "geography: Truro–Exeter is about 119 km in a straight line"; ($km>117) && ($km<121); String($km))
