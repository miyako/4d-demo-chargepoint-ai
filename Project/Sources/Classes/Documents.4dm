// Printed documents. A model is built from records, paginated, then laid out with the Doc* print forms.
// Invoices print only what was stored at issue, so a reprint is identical to the original.
property pageBudget : Integer

singleton Class constructor()
	This.pageBudget:=735

Function _doc($title : Text; $number : Text; $subtitle : Text; $left : Text; $right : Text) : Object
	return {title: $title; number: $number; subtitle: $subtitle; left: $left; right: $right; operator: cs.Prefs.me.data().operatorName; rows: []; footer: ""; cols: [215; 85; 85; 85; 85]}

// Column widths (points, 555 in all) stay with each row, so one document can hold different tables.
Function _row($doc : Object; $kind : Text; $cells : Collection)
	var $row : Object:={kind: $kind; c1: ""; c2: ""; c3: ""; c4: ""; c5: ""; cols: $doc.cols}
	var $i : Integer
	For ($i; 0; $cells.length-1)
		$row["c"+String($i+1)]:=String($cells[$i])
	End for
	$doc.rows.push($row)

Function _figure($doc : Object; $picture : Picture)
	$doc.rows.push({kind: "fig"; figure: $picture})

Function invoice($i : cs.InvoiceEntity) : Object
	var $m : cs.Money:=cs.Money.me
	var $credit : Boolean:=($i.kind="Credit")
	var $doc : Object:=This._doc($credit ? "Credit note" : "Invoice"; $i.number; "Charging in "+cs.Clock.me.monthLabel($i.periodFromMin)+" · contract "+$i.contract.number; "Billed to\n"+$i.billedTo; "Issued "+cs.Clock.me.longDay($i.issuedMin)+"\n"+($credit ? ("Credits "+$i.creditsNumber) : ("Due "+cs.Clock.me.longDay($i.dueMin)))+"\nCurrency GBP\nBilling run "+$i.run.number)
	This._row($doc; "th"; ["Charge"; "Quantity"; "Unit"; "Unit price"; "Amount"])
	var $l : cs.InvoiceLineEntity
	For each ($l; $i.lines.orderBy("position"))
		This._row($doc; "tr"; [$l.label; String($l.quantity; "###,##0.###"); $l.unit; ($l.unitPrice=0) ? "" : String($l.unitPrice; "###,##0.00##;-###,##0.00##"); $m.text($l.amount)])
	End for each
	This._row($doc; "total"; [""; ""; ""; "Net"; $m.text($i.netAmount)])
	This._row($doc; "tr"; [""; ""; ""; "VAT "+String($i.taxRate)+" %"; $m.text($i.taxAmount)])
	This._row($doc; "total"; [""; ""; ""; $credit ? "Credit" : "Total due"; $m.text($i.totalAmount)])
	If ($i.reason#"")
		This._row($doc; "note"; [($credit ? "Reason: " : "CREDITED: ")+$i.reason])
	End if
	If ($i.sessions.length>0)
		$doc.cols:=[78; 92; 190; 85; 110]
		This._row($doc; "h"; ["Session annex"])
		This._row($doc; "th"; ["Session"; "Started"; "Station"; "Energy kWh"; "Net amount"])
		var $s : cs.InvoiceSessionEntity
		For each ($s; $i.sessions.orderBy("session.startMin"))
			This._row($doc; "tr"; [$s.session.number; cs.Clock.me.label($s.session.startMin); $s.session.connector.charger.station.name; String($s.session.energyKWh; "##0.00"); $m.text($s.amount)])
		End for each
		This._row($doc; "total"; [String($i.sessions.length)+" sessions"; ""; ""; String(Round($i.sessions.session.sum("energyKWh"); 2); "###,##0.00"); $m.text(Round($i.sessions.sum("amount"); 2))])
	End if
	$doc.footer:="Amounts are those recorded at issue and do not change on reprint. Sessions are net of VAT and include contract discounts."
	return $doc

Function workOrder($w : cs.WorkOrderEntity) : Object
	var $st : cs.StationEntity:=$w.station
	var $who : Text:=($w.technician=Null) ? "Not yet assigned" : $w.technician.name
	var $doc : Object:=This._doc("Work order"; $w.number; $w.title; $st.name+"\n"+$st.town+"\nHost: "+$st.hostName+"\n"+String($st.lat; "#0.0000")+", "+String($st.lon; "#0.0000;-#0.0000"); "Technician: "+$who+"\nPlanned "+cs.Clock.me.label($w.plannedStartMin)+(($w.plannedEndMin>0) ? ("–"+cs.Clock.me.hhmm($w.plannedEndMin)) : "")+"\nDue "+cs.Clock.me.label($w.dueMin)+"\nPriority "+String($w.priority)+" · "+$w.status)
	$doc.cols:=[140; 415; 0; 0; 0]
	This._row($doc; "h"; ["The job"])
	This._row($doc; "tr"; ["Type"; $w.kind+", "+$w.skill.name])
	If ($w.fault#Null)
		This._row($doc; "tr"; ["Fault"; $w.fault.number+" · "+$w.fault.code+" · "+$w.fault.severity])
		This._row($doc; "tr"; ["Connector"; $w.fault.connector.title])
		This._row($doc; "tr"; ["Charger"; $w.fault.connector.charger.maker+", serial "+$w.fault.connector.charger.serial+", warranty to "+cs.Clock.me.longDay($w.fault.connector.charger.warrantyUntilMin)])
		This._row($doc; "tr"; ["Reported"; cs.Clock.me.label($w.fault.reportedMin)+" by "+Lowercase($w.fault.source)])
		$doc.cols:=[95; 90; 280; 90; 0]
		This._row($doc; "h"; ["Earlier faults on this connector"])
		This._row($doc; "th"; ["Fault"; "Reported"; "Description"; "Resolved"])
		var $f : cs.FaultEntity
		var $earlier : cs.FaultSelection:=ds.Fault.query("connectorID = :1 and ID # :2 and reportedMin < :3"; $w.fault.connectorID; $w.faultID; $w.raisedMin).orderBy("reportedMin desc")
		If ($earlier.length=0)
			This._row($doc; "tr"; ["None recorded"; ""; ""; ""])
		End if
		For each ($f; $earlier.slice(0; 8))
			This._row($doc; "tr"; [$f.number+" "+$f.code; cs.Clock.me.label($f.reportedMin); $f.description; cs.Clock.me.label($f.resolvedMin)])
		End for each
	End if
	$doc.cols:=[330; 75; 75; 75; 0]
	This._row($doc; "h"; ["Safety and test checks"])
	This._row($doc; "th"; ["Check"; "Before"; "After"; "Initials"])
	var $check : Text
	For each ($check; ["Supply isolated and proved dead"; "Enclosure, cable and plug free of damage"; "Earth continuity and residual-current device"; "Emergency stop"; "Test charge and meter reading"; "Payment terminal and back-office link"])
		This._row($doc; "check"; [$check; "________"; "________"; "________"])
	End for each
	$doc.cols:=[95; 100; 260; 100; 0]
	This._row($doc; "h"; ["Record"])
	var $e : cs.AuditEventEntity
	For each ($e; ds.AuditEvent.query("subject = :1 and subjectID = :2"; "WorkOrder"; $w.ID).orderBy("atMin asc, ID asc"))
		This._row($doc; "tr"; [cs.Clock.me.label($e.atMin); $e.kind; $e.detail; $e.actor])
	End for each
	This._row($doc; "note"; ["Host signature: ______________________________      Technician signature: ______________________________"])
	$doc.footer:="Printed "+cs.Clock.me.label(cs.Clock.me.now())+". The electronic record is authoritative."
	return $doc

Function energyReport($from : Integer; $to : Integer) : Object
	var $m : cs.Money:=cs.Money.me
	var $rows : Collection:=cs.Energy.me.reconciliation($from; $to)
	var $flagged : Collection:=$rows.query("flag = :1"; True)
	var $doc : Object:=This._doc("Energy and margin report"; cs.Clock.me.monthLabel($from); "Supplier bills against station meters and sales"; "Stations billed: "+String($rows.length)+"\nBills outside tolerance: "+String($flagged.length)+"\nTolerance "+String(cs.Energy.me.tolerance*100)+" % over metered energy"; "Bought "+String(Round($rows.sum("billedKWh"); 0); "###,##0")+" kWh\nDelivered "+String(Round($rows.sum("metered"); 0); "###,##0")+" kWh\nEnergy cost "+$m.text(Round($rows.sum("amount"); 2))+"\nSales, net "+$m.text(Round($rows.sum("sales"); 2)))
	This._row($doc; "h"; ["Margin by station"])
	var $bars : Collection:=[]
	var $r : Object
	For each ($r; $rows.orderBy("margin desc").slice(0; 14))
		$bars.push({value: ($r.margin>0) ? $r.margin : 0; label: Substring($r.station; 1; 5); mark: $r.flag})
	End for each
	This._figure($doc; cs.Svg.me.bars($bars; 555; 130; "£ net margin, best 14 stations (amber: bill outside tolerance)"; cs.Theme.me.paper()))
	$doc.cols:=[185; 90; 90; 60; 130]
	This._row($doc; "h"; ["Reconciliation"])
	This._row($doc; "th"; ["Station"; "Billed kWh"; "Metered kWh"; "Over"; "Cost / status"])
	For each ($r; $rows)
		This._row($doc; $r.flag ? "flag" : "tr"; [$r.station; String(Round($r.billedKWh; 0); "###,##0"); String(Round($r.metered; 0); "###,##0"); String(Round($r.loss*100; 1); "##0.0")+" %"; $m.text($r.amount)+"  "+$r.status])
	End for each
	This._row($doc; "total"; ["All stations"; String(Round($rows.sum("billedKWh"); 0); "###,##0"); String(Round($rows.sum("metered"); 0); "###,##0"); ""; $m.text(Round($rows.sum("amount"); 2))])
	$doc.footer:="Sales are net of VAT and discounts. Losses up to the tolerance are normal charger and cable losses."
	return $doc

Function performanceReport($from : Integer; $to : Integer) : Object
	var $m : cs.Money:=cs.Money.me
	var $rows : Collection:=cs.Network.me.performance($from; $to).orderBy("revenue desc")
	var $doc : Object:=This._doc("Station performance"; String(($to-$from)\1440)+" days"; cs.Clock.me.longDay($from)+" to "+cs.Clock.me.longDay($to-1); "Sessions "+String($rows.sum("sessions"); "###,##0")+"\nEnergy "+String(Round($rows.sum("kWh"); 0); "###,##0")+" kWh"; "Revenue, net "+$m.text(Round($rows.sum("revenue"); 2))+"\nEnergy margin "+$m.text(Round($rows.sum("margin"); 2)))
	This._row($doc; "h"; ["When connectors are occupied (share of capacity, %)"])
	This._figure($doc; cs.Svg.me.heatmap(cs.Network.me.heatmap(0; $from; $to); 555; 130; cs.Theme.me.paper()))
	$doc.cols:=[195; 90; 90; 90; 90]
	This._row($doc; "h"; ["Stations by revenue"])
	This._row($doc; "th"; ["Station"; "Sessions"; "Occupied"; "Available"; "Revenue"])
	var $r : Object
	For each ($r; $rows)
		This._row($doc; ($r.availability<0.95) ? "flag" : "tr"; [$r.name; String($r.sessions; "###,##0"); String(Round($r.utilisation*100; 1); "##0.0")+" %"; String(Round($r.availability*100; 1); "##0.0")+" %"; $m.text(Round($r.revenue; 2))])
	End for each
	$doc.footer:="Highlighted stations were available for less than 95 % of the period."
	return $doc

Function tariffSheet($v : cs.TariffVersionEntity) : Object
	var $plan : cs.TariffPlanEntity:=$v.plan
	var $doc : Object:=This._doc("Tariff sheet"; $plan.code+" v"+String($v.version); $plan.name+" · "+$plan.description; "Status: "+cs.TariffService.me.state($v; cs.Clock.me.now())+"\n"+(($v.status="Draft") ? "DRAFT: not for publication" : ("Applies from "+cs.Clock.me.label($v.validFromMin))); "Connection fee "+cs.Money.me.text($v.sessionFee)+"\nIdle fee "+cs.Money.me.pence($v.idleFeePerMin)+" a minute after "+String($v.idleGraceMin)+" min\nPrices exclude VAT")
	This._row($doc; "h"; ["Price through the day, per kWh"])
	This._figure($doc; cs.Svg.me.tariff(cs.Rating.me.grid($v.ID); 555; 130; cs.Theme.me.paper()))
	$doc.cols:=[180; 95; 90; 95; 95]
	This._row($doc; "h"; ["Bands"])
	This._row($doc; "th"; ["Band"; "Days"; "Hours"; "Excl. VAT"; "Incl. VAT"])
	var $b : cs.TariffBandEntity
	For each ($b; $v.bands.orderBy("dayKind, fromHour"))
		This._row($doc; "tr"; [$b.label; $b.dayKind; String($b.fromHour; "00")+":00–"+String($b.toHour; "00")+":00"; cs.Money.me.pence($b.pricePerKWh); cs.Money.me.pence($b.pricePerKWh*1.2)])
	End for each
	This._row($doc; "h"; ["Stations on this tariff"])
	$doc.cols:=[250; 305; 0; 0; 0]
	var $s : cs.StationEntity
	For each ($s; $plan.stations.orderBy("name"))
		This._row($doc; "tr"; [$s.name; $s.town])
	End for each
	$doc.footer:="Energy is charged by the band in which it is delivered. The price in force when a session starts applies to all of it."
	return $doc

Function rowHeight($row : Object) : Integer
	Case of
		: ($row.kind="fig")
			return 140
		: ($row.kind="h")
			return 28
		: ($row.kind="check")
			return 20
	End case
	return 17

// Splits rows into pages. Column headings repeat, and a section title never ends a page.
Function paginate($doc : Object) : Collection
	var $pages : Collection:=[[]]
	var $used : Integer:=142
	var $header : Object:=Null
	var $row : Object
	For each ($row; $doc.rows)
		If ($row.kind="h")
			$header:=Null
		End if
		var $keep : Integer:=($row.kind="h") ? 51 : (($row.kind="th") ? 34 : 0)
		If (($used+This.rowHeight($row)+$keep)>This.pageBudget)
			$pages.push([])
			$used:=142
			If ($header#Null) && ($row.kind#"th")
				$pages[($pages.length-1)].push($header)
				$used+=17
			End if
		End if
		$pages[($pages.length-1)].push($row)
		$used+=This.rowHeight($row)
		If ($row.kind="th")
			$header:=$row
		End if
	End for each
	return $pages

Function toPDF($doc : Object; $file : 4D.File) : Object
	Try
		If ($file.exists)
			$file.delete()
		End if
		SET PRINT OPTION(Paper option; "A4")
		SET PRINT OPTION(Destination option; 3; $file.platformPath)
		var $pages : Integer:=This._print($doc)
		If ($pages=0) || (Not($file.exists))
			return {success: False; message: "The PDF was not produced."}
		End if
		return {success: True; pages: $pages; path: $file.platformPath}
	Catch
		return {success: False; message: Last errors[0].message}
	End try

Function preview($doc : Object)
	SET PRINT PREVIEW(True)
	This._print($doc)
	SET PRINT PREVIEW(False)

Function _print($doc : Object) : Integer
	var $pages : Collection:=This.paginate($doc)
	OPEN PRINTING JOB
	If (OK=0)
		return 0
	End if
	var $n : Integer
	For ($n; 0; $pages.length-1)
		var $head : Object:={title: $doc.title; number: $doc.number; subtitle: $doc.subtitle; left: $doc.left; right: $doc.right; operator: $doc.operator; pageLabel: "Page "+String($n+1)+" of "+String($pages.length)}
		Print form("DocHead"; $head)
		var $row : Object
		For each ($row; $pages[$n])
			Case of
				: ($row.kind="fig")
					Print form("DocFig"; $row)
				: ($row.kind="h")
					Print form("DocSection"; $row)
				: ($row.kind="check")
					Print form("DocCheck"; $row)
				Else
					Print form("DocRow"; $row)
			End case
		End for each
		Print form("DocFoot"; {footer: $doc.footer; operator: $doc.operator})
		If ($n<($pages.length-1))
			PAGE BREAK(>)
		End if
	End for
	CLOSE PRINTING JOB
	return $pages.length
