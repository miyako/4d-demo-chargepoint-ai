// One small dialog for the few questions the workspaces ask: up to three rows, each a list or a text.
// $rows: [{label; values}] or [{label; text}]
property title; hint; label0; label1; label2; text0; text1; text2 : Text
property drop0; drop1; drop2 : Object

Class constructor($title : Text; $hint : Text; $rows : Collection)
	This.title:=$title
	This.hint:=$hint
	var $i : Integer
	For ($i; 0; 2)
		var $row : Object:=($i<$rows.length) ? $rows[$i] : {label: ""}
		This["label"+String($i)]:=$row.label
		This["text"+String($i)]:=($row.text=Null) ? "" : String($row.text)
		This["drop"+String($i)]:=($row.values=Null) ? {values: []; index: -1} : {values: $row.values; index: 0; currentValue: $row.values[0]}
	End for

Function onFormEvent($event : Object)
	If ($event.code=On Load)
		var $i : Integer
		For ($i; 0; 2)
			var $list : Boolean:=(This["drop"+String($i)].values.length>0)
			OBJECT SET VISIBLE(*; "dd_"+String($i); $list)
			OBJECT SET VISIBLE(*; "in_"+String($i); Not($list) && (This["label"+String($i)]#""))
		End for
	End if

Function show() : Boolean
	var $window : Integer:=Open form window("Ask"; Movable form dialog box)
	SET WINDOW TITLE("ChargePoint"; $window)
	DIALOG("Ask"; This)
	var $ok : Boolean:=(OK=1)
	CLOSE WINDOW($window)
	return $ok

Function answer($i : Integer) : Text
	var $drop : Object:=This["drop"+String($i)]
	return ($drop.index>=0) ? String($drop.values[$drop.index]) : This["text"+String($i)]

Function index($i : Integer) : Integer
	return This["drop"+String($i)].index
