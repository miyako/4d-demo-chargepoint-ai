// Network time. Every moment is a whole minute since Monday 1 January 2024 on the UK wall clock,
// so intervals compare exactly and the weekday is a simple remainder. The workstation may be anywhere.
property epoch : Date

singleton Class constructor()
	This.epoch:=!2024-01-01!

Function at($day : Date; $hour : Integer; $minute : Integer) : Integer
	return (($day-This.epoch)*1440)+($hour*60)+$minute

Function now() : Integer
	return This.fromISO(Timestamp)

Function day($min : Integer) : Date
	return This.epoch+($min\1440)

Function dayStart($min : Integer) : Integer
	return ($min\1440)*1440

// 0 = Monday … 6 = Sunday
Function weekday($min : Integer) : Integer
	return ($min\1440)%7

Function dayKind($min : Integer) : Text
	return ((($min\1440)%7)>=5) ? "Weekend" : "Weekday"

Function hour($min : Integer) : Integer
	return ($min%1440)\60

// First minute of the month containing $min, moved by $offset months.
Function monthStart($min : Integer; $offset : Integer) : Integer
	var $d : Date:=This.day($min)
	return This.at(Add to date(Add to date(!00-00-00!; Year of($d); Month of($d); 1); 0; $offset; 0); 0; 0)

Function months() : Collection
	return ["Jan"; "Feb"; "Mar"; "Apr"; "May"; "Jun"; "Jul"; "Aug"; "Sep"; "Oct"; "Nov"; "Dec"]

Function monthLabel($min : Integer) : Text
	var $d : Date:=This.day($min)
	return This.months()[(Month of($d)-1)]+" "+String(Year of($d))

Function hhmm($min : Integer) : Text
	return String(($min%1440)\60; "00")+":"+String($min%60; "00")

Function dayLabel($min : Integer) : Text
	var $d : Date:=This.day($min)
	return ["Mon"; "Tue"; "Wed"; "Thu"; "Fri"; "Sat"; "Sun"][This.weekday($min)]+" "+String(Day of($d))+" "+This.months()[(Month of($d)-1)]

Function label($min : Integer) : Text
	If ($min<=0)
		return "—"
	End if
	var $d : Date:=This.day($min)
	return String(Day of($d))+" "+This.months()[(Month of($d)-1)]+" "+This.hhmm($min)

Function longDay($min : Integer) : Text
	var $d : Date:=This.day($min)
	return String(Day of($d))+" "+This.months()[(Month of($d)-1)]+" "+String(Year of($d))

Function lastSunday($year : Integer; $month : Integer) : Date
	var $d : Date:=Add to date(Add to date(!00-00-00!; $year; $month; 1); 0; 1; -1)
	return $d-(Day number($d)-1)

// UTC minute → UK wall clock: summer time runs from 01:00 UTC on the last Sunday of March to that of October.
Function toLocal($utc : Integer) : Integer
	var $year : Integer:=Year of(This.day($utc))
	var $from : Integer:=This.at(This.lastSunday($year; 3); 1; 0)
	var $to : Integer:=This.at(This.lastSunday($year; 10); 1; 0)
	return (($utc>=$from) && ($utc<$to)) ? ($utc+60) : $utc

// "2026-12-26T00:30Z" or with seconds → network minute; -1 when malformed. Without Z the text is already local.
Function fromISO($iso : Text) : Integer
	If (Not(Match regex("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}.*$"; $iso)))
		return -1
	End if
	var $d : Date:=Add to date(!00-00-00!; Num(Substring($iso; 1; 4)); Num(Substring($iso; 6; 2)); Num(Substring($iso; 9; 2)))
	var $min : Integer:=This.at($d; Num(Substring($iso; 12; 2)); Num(Substring($iso; 15; 2)))
	return (Substring($iso; Length($iso))="Z") ? This.toLocal($min) : $min

// Inverse of toLocal, used only to build API requests.
Function utcISO($local : Integer) : Text
	var $utc : Integer:=(This.toLocal($local-60)=$local) ? ($local-60) : $local
	var $d : Date:=This.day($utc)
	return String(Year of($d); "0000")+"-"+String(Month of($d); "00")+"-"+String(Day of($d); "00")+"T"+This.hhmm($utc)+"Z"
