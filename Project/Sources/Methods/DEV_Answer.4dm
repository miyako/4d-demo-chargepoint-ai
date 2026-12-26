// Answers one dialog of the application window from the keyboard, as DialogCheck asks.
#DECLARE($process : Integer; $window : Integer; $keys : Collection; $name : Text; $native : Boolean)
var $i : Integer
For ($i; 1; $native ? 0 : 60)
	DELAY PROCESS(Current process; 5)
	If (Frontmost window#$window) && (Window process(Frontmost window)=$process)
		break
	End if
End for
If ($i>60) && Not($native)
	return  // no dialog opened, so there is nothing to answer
End if
DELAY PROCESS(Current process; $native ? 120 : 40)  // a macOS panel is not a 4D window, so it cannot be detected
// The script beside this tool takes a picture of the open dialog while the marker exists.
var $marker : 4D.File:=File("/PACKAGE/Data/dialogs/open.txt")
$marker.setText($name+" front="+String(Frontmost window#$window))
For ($i; 1; 40)
	DELAY PROCESS(Current process; 3)
	If (Not($marker.exists))
		break
	End if
End for
var $k : Text
For each ($k; $keys)
	Case of
		: ($k="return")
			POST KEY(Carriage return; 0; $process)
		: ($k="tab")
			POST KEY(Tab; 0; $process)
		: ($k="esc")
			POST KEY(Escape; 0; $process)
		: ($k="all")
			POST KEY(Character code("a"); Command key mask; $process)
		Else
			var $c : Text
			For each ($c; Split string($k; ""))
				POST KEY(Character code($c); 0; $process)
			End for each
	End case
	DELAY PROCESS(Current process; 12)
End for each
