// Shared behaviour of the workspace pages. A page gathers input, calls a service and shows the outcome;
// business rules stay in the services.
property shell : Object
property message : Text

Class constructor($shell : Object)
	This.shell:=$shell
	This.message:=""

Function now() : Integer
	return cs.Clock.me.now()

Function actor() : Text
	return This.shell.user

Function tokens() : Object
	return This.shell.tokens()

Function prefs() : Object
	return cs.Prefs.me.data()

Function drop($values : Collection; $current : Text) : Object
	If ($values.length=0)
		return {values: []; index: -1; currentValue: ""}
	End if
	var $i : Integer:=$values.indexOf($current)
	$i:=($i<0) ? 0 : $i
	return {values: $values; index: $i; currentValue: $values[$i]}

Function choice($drop : Object) : Text
	If ($drop=Null) || ($drop.index<0) || ($drop.index>=$drop.values.length)
		return ""
	End if
	return String($drop.values[$drop.index])

// Shows the outcome of a service call; a refusal is announced as well as written.
Function report($result : Object; $done : Text) : Boolean
	This.message:=$result.success ? $done : ("Not done. "+String($result.message))
	If (Not($result.success))
		BEEP
	End if
	return $result.success

Function periods() : Collection
	return ["Last 7 days"; "Last 30 days"; "Last 90 days"]

// {from; to; step}: whole days, today excluded. step is the bar width of trends, in days.
Function window($label : Text) : Object
	var $to : Integer:=cs.Clock.me.dayStart(This.now())
	var $days : Integer:=($label="Last 7 days") ? 7 : (($label="Last 90 days") ? 90 : 30)
	return {from: $to-($days*1440); to: $to; days: $days; step: ($days=90) ? 7 : 1}

// The completed months that hold sessions, newest first.
Function months() : Collection
	var $out : Collection:=[]
	var $first : Integer:=Num(ds.ChargingSession.all().min("startMin"))
	var $m : Integer
	For ($m; -1; -5; -1)
		var $from : Integer:=cs.Clock.me.monthStart(This.now(); $m)
		If ($from>=(cs.Clock.me.dayStart($first)-1440))
			$out.push({label: cs.Clock.me.monthLabel($from); from: $from; to: cs.Clock.me.monthStart(This.now(); $m+1)})
		End if
	End for
	return $out

Function savePDF($doc : Object; $suggested : Text)
	var $name : Text:=Select document($suggested; ".pdf"; "Save PDF"; File name entry)
	If (OK=1)
		var $result : Object:=cs.Documents.me.toPDF($doc; File(DOCUMENT; fk platform path))
		If (This.report($result; "Saved "+String(Num($result.pages))+" page(s)."))
			OPEN URL("file://"+Convert path system to POSIX($result.path; *))
		End if
	End if

Function select($list : Text; $rows : Collection; $key : Text; $value : Variant)
	var $pos : Integer:=$rows.extract($key).indexOf($value)
	If ($pos>=0)
		LISTBOX SELECT ROW(*; $list; $pos+1; lk replace selection)
		OBJECT SET SCROLL POSITION(*; $list; $pos+1)
	Else
		LISTBOX SELECT ROW(*; $list; 0; lk remove from selection)
	End if

// Overridden by the pages.
Function load()

Function clicked($name : Text)

Function changed($name : Text)

Function selected($name : Text)

Function opened($name : Text)
