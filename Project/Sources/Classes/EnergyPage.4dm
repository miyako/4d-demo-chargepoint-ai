// What the energy cost, whether the bill is right, and when buying or charging is cheap and clean.
property purchaseID : Integer
property ddMonth; row : Object
property monthList; rows : Collection
property advice; summary : Text
property market; carbon : Picture

Class extends Page

Class constructor($shell : Object)
	Super($shell)
	This.purchaseID:=0

Function start()
	This.monthList:=This.months()
	This.ddMonth:=This.drop(This.monthList.extract("label"); "")

Function month() : Object
	return This.monthList[This.ddMonth.index]

Function series($rows : Collection; $key : Text) : Collection
	var $out : Collection:=[]
	var $r : Object
	For each ($r; $rows)
		$out.push({atMin: $r.slotMin; value: $r[$key]})
	End for each
	return $out

Function load()
	var $now : Integer:=This.now()
	var $prices : Collection:=ds.MarketPrice.all().orderBy("slotMin").toCollection("slotMin,price")
	var $slots : Collection:=ds.CarbonSlot.all().orderBy("slotMin").toCollection("slotMin,intensity,level")
	This.market:=cs.Svg.me.series(This.series($prices; "price"); 592; 194; $now; "Wholesale price, £/MWh (Elexon market index)"; This.tokens())
	This.carbon:=cs.Svg.me.series(This.series($slots; "intensity"); 592; 194; $now; "Carbon forecast, South West England, gCO₂/kWh (NESO)"; This.tokens())
	This.advice:=This.advise($prices; $slots; $now)
	var $m : Object:=This.month()
	This.rows:=cs.Energy.me.reconciliation($m.from; $m.to)
	var $r : Object
	For each ($r; This.rows)
		$r.mark:=($r.flag && ($r.status="Received")) ? "▲" : ""
		$r.billedText:=String(Round($r.billedKWh; 0); "###,##0")
		$r.meteredText:=String(Round($r.metered; 0); "###,##0")
		$r.lossText:=String(Round($r.loss*100; 1); "##0.0;-##0.0")+" %"
		$r.costText:=cs.Money.me.text($r.amount)
		$r.salesText:=cs.Money.me.text($r.sales)
		$r.marginText:=cs.Money.me.text($r.margin)
	End for each
	var $flagged : Integer:=This.rows.query("flag = :1 and status = :2"; True; "Received").length
	This.summary:=$m.label+": bought for "+cs.Money.me.whole(This.rows.sum("amount"))+", sold for "+cs.Money.me.whole(This.rows.sum("sales"))+". "+(($flagged=0) ? "No bill needs a decision." : (String($flagged)+" bill(s) marked ▲ exceed the tolerance."))
	This.select("lb_rec"; This.rows; "id"; This.purchaseID)

// The cleanest three hours ahead, and yesterday's price range: useful for depot charging windows.
Function advise($prices : Collection; $slots : Collection; $now : Integer) : Text
	var $text : Text:=""
	var $ahead : Collection:=$slots.query("slotMin >= :1"; $now-30)
	If ($ahead.length>=6)
		var $best : Real:=100000
		var $i; $k; $at : Integer
		For ($i; 0; $ahead.length-6)
			var $sum : Real:=0
			For ($k; 0; 5)
				$sum+=$ahead[($i+$k)].intensity
			End for
			If ($sum<$best)
				$best:=$sum
				$at:=$ahead[$i].slotMin
			End if
		End for
		$text:="Cleanest three hours ahead: "+cs.Clock.me.dayLabel($at)+" "+cs.Clock.me.hhmm($at)+"–"+cs.Clock.me.hhmm($at+180)+", about "+String(Round($best/6; 0))+" g/kWh. "
	End if
	If ($prices.length>0)
		var $low : Object:=$prices.orderBy("price asc")[0]
		var $high : Object:=$prices.orderBy("price desc")[0]
		$text+="Stored wholesale prices ran from £"+String($low.price; "##0.00;-##0.00")+" ("+cs.Clock.me.label($low.slotMin)+") to £"+String($high.price; "##0.00")+" a MWh ("+cs.Clock.me.label($high.slotMin)+")."
	End if
	return $text

Function purchase() : cs.EnergyPurchaseEntity
	return (This.purchaseID>0) ? ds.EnergyPurchase.get(This.purchaseID) : Null

Function decide($status : Text; $remark : Text) : Boolean
	var $r : Object:=cs.Energy.me.decide(This.purchase(); $status; $remark; This.now(); This.actor())
	This.load()
	return This.report($r; This.purchase().reference+" is now "+Lowercase($status)+".")

Function clicked($name : Text)
	var $m : Object:=This.month()
	var $why : Text
	Case of
		: ($name="btn_feeds")
			var $a : Object:=cs.Feeds.me.refreshMarket(This.now())
			var $b : Object:=cs.Feeds.me.refreshCarbon(This.now())
			This.load()
			This.message:=(($a.success) ? "Prices updated. " : ("Prices kept from before: "+$a.message+" "))+(($b.success) ? "Carbon forecast updated." : ("Carbon forecast kept from before: "+$b.message))
		: ($name="btn_eprev")
			cs.Documents.me.preview(cs.Documents.me.energyReport($m.from; $m.to))
		: ($name="btn_epdf")
			This.savePDF(cs.Documents.me.energyReport($m.from; $m.to); "Energy report "+$m.label+".pdf")
		: (This.purchase()=Null)
			This.message:="Select a supplier bill first."
		: ($name="btn_approve")
			This.decide("Approved"; "")
		: ($name="btn_approvewhy") || ($name="btn_dispute")
			$why:=Request(($name="btn_dispute") ? "What is wrong with this bill?" : "Why is the difference acceptable?"; ""; ($name="btn_dispute") ? "Dispute" : "Approve"; "Cancel")
			If (OK=1)
				This.decide(($name="btn_dispute") ? "Disputed" : "Approved"; $why)
			End if
	End case

Function changed($name : Text)
	This.message:=""
	This.load()

Function selected($name : Text)
	If (This.row#Null)
		This.purchaseID:=This.row.id
		This.message:=""
	End if

Function opened($name : Text)
	If (This.row#Null)
		This.shell.sea.apply({kind: "Sessions"; stationID: This.row.stationID; fromMin: This.month().from; toMin: This.month().to})
		This.shell.go(7)
	End if
