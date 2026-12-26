// Tariff versions: Draft → Published. A published version is never edited; a later one takes over at its start.
singleton Class constructor()

Function versionAt($planID : Integer; $min : Integer) : cs.TariffVersionEntity
	return ds.TariffVersion.query("planID = :1 and status = :2 and validFromMin <= :3"; $planID; "Published"; $min).orderBy("validFromMin desc").first()

Function draft($plan : cs.TariffPlanEntity) : cs.TariffVersionEntity
	return ds.TariffVersion.query("planID = :1 and status = :2"; $plan.ID; "Draft").first()  // not the cached relation

// The minute at which a published version stops applying, or 0 while nothing replaces it.
Function endsAt($v : cs.TariffVersionEntity) : Integer
	var $next : cs.TariffVersionEntity:=ds.TariffVersion.query("planID = :1 and status = :2 and validFromMin > :3"; $v.planID; "Published"; $v.validFromMin).orderBy("validFromMin asc").first()
	return ($next=Null) ? 0 : $next.validFromMin

Function state($v : cs.TariffVersionEntity; $now : Integer) : Text
	If ($v.status="Draft")
		return "Draft"
	End if
	If ($v.validFromMin>$now)
		return "Scheduled"
	End if
	var $end : Integer:=This.endsAt($v)
	return (($end>0) && ($end<=$now)) ? "Superseded" : "In force"

// Opens the next version as a copy of the one in force. An existing draft is returned unchanged.
Function newDraft($plan : cs.TariffPlanEntity; $now : Integer; $actor : Text) : Object
	var $open : cs.TariffVersionEntity:=This.draft($plan)
	If ($open#Null)
		return {success: True; versionID: $open.ID; existing: True}
	End if
	return cs.Db.me.atomic(Formula(cs.TariffService.me._newDraft($plan; $now; $actor)))

Function _newDraft($plan : cs.TariffPlanEntity; $now : Integer; $actor : Text) : Object
	var $base : cs.TariffVersionEntity:=This.versionAt($plan.ID; $now)
	var $v : cs.TariffVersionEntity:=ds.TariffVersion.new()
	$v.plan:=$plan
	$v.version:=ds.TariffVersion.query("planID = :1"; $plan.ID).max("version")+1
	$v.status:="Draft"
	$v.sessionFee:=$base.sessionFee
	$v.idleFeePerMin:=$base.idleFeePerMin
	$v.idleGraceMin:=$base.idleGraceMin
	$v.note:="Copied from version "+String($base.version)
	cs.Db.me.save($v)
	var $b : cs.TariffBandEntity
	For each ($b; $base.bands)
		var $copy : cs.TariffBandEntity:=ds.TariffBand.new()
		$copy.tariffVersion:=$v
		$copy.dayKind:=$b.dayKind
		$copy.fromHour:=$b.fromHour
		$copy.toHour:=$b.toHour
		$copy.label:=$b.label
		$copy.pricePerKWh:=$b.pricePerKWh
		cs.Db.me.save($copy)
	End for each
	cs.Audit.me.log("TariffVersion"; $v.ID; "Draft"; $plan.name+" version "+String($v.version)+" drafted"; $now; $actor)
	return {versionID: $v.ID}

// Replaces one band of a draft.
Function setBand($band : cs.TariffBandEntity; $fromHour : Integer; $toHour : Integer; $price : Real; $actor : Text) : Object
	$band.reload()
	If ($band.tariffVersion.status#"Draft")
		return {success: False; message: "Published prices cannot be edited. Open a new draft version."}
	End if
	If ($fromHour<0) || ($toHour>24) || ($toHour<=$fromHour)
		return {success: False; message: "A band runs from hour 0–23 to a later hour, 24 at most."}
	End if
	If ($price<=0) || ($price>2)
		return {success: False; message: "Enter a price between 0.1p and 200p per kWh."}
	End if
	$band.fromHour:=$fromHour
	$band.toHour:=$toHour
	$band.pricePerKWh:=Round($price; 4)
	var $status : Object:=$band.save()
	cs.Rating.me.forget($band.versionID)
	return {success: $status.success; message: String($status.statusText)}

// Sets the fees of a draft.
Function setFees($v : cs.TariffVersionEntity; $sessionFee : Real; $idleFee : Real; $grace : Integer) : Object
	$v.reload()
	If ($v.status#"Draft")
		return {success: False; message: "Published prices cannot be edited. Open a new draft version."}
	End if
	If ($sessionFee<0) || ($idleFee<0) || ($grace<0)
		return {success: False; message: "Fees and free minutes cannot be negative."}
	End if
	$v.sessionFee:=Round($sessionFee; 2)
	$v.idleFeePerMin:=Round($idleFee; 3)
	$v.idleGraceMin:=$grace
	var $status : Object:=$v.save()
	return {success: $status.success; message: String($status.statusText)}

// Every hour of both day kinds must be priced exactly once.
Function coverageProblems($v : cs.TariffVersionEntity) : Collection
	var $out : Collection:=[]
	var $kind : Text
	For each ($kind; ["Weekday"; "Weekend"])
		var $h : Integer
		For ($h; 0; 23)
			var $n : Integer:=ds.TariffBand.query("versionID = :1 and dayKind = :2 and fromHour <= :3 and toHour > :3"; $v.ID; $kind; $h).length
			If ($n#1)
				$out.push($kind+" "+String($h; "00")+":00 is "+(($n=0) ? "not priced." : "priced "+String($n)+" times."))
			End if
		End for
	End for each
	return $out

Function publish($v : cs.TariffVersionEntity; $fromMin : Integer; $now : Integer; $actor : Text) : Object
	$v.reload()
	If ($v.status#"Draft")
		return {success: False; message: "Version "+String($v.version)+" is already published."}
	End if
	If ($fromMin<=$now)
		return {success: False; message: "A new tariff must start in the future: sessions already rated keep their prices."}
	End if
	If (ds.TariffVersion.query("planID = :1 and status = :2 and validFromMin >= :3"; $v.planID; "Published"; $fromMin).length>0)
		return {success: False; message: "Another published version already starts on or after that date."}
	End if
	var $gaps : Collection:=This.coverageProblems($v)
	If ($gaps.length>0)
		return {success: False; message: $gaps.slice(0; 3).join(" ")}
	End if
	return cs.Db.me.atomic(Formula(cs.TariffService.me._publish($v; $fromMin; $now; $actor)))

Function _publish($v : cs.TariffVersionEntity; $fromMin : Integer; $now : Integer; $actor : Text) : Object
	$v.status:="Published"
	$v.validFromMin:=$fromMin
	$v.publishedMin:=$now
	cs.Db.me.save($v)
	cs.Audit.me.log("TariffVersion"; $v.ID; "Published"; $v.plan.name+" version "+String($v.version)+" applies from "+cs.Clock.me.label($fromMin); $now; $actor)
	return {}
