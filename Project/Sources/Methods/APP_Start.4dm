// Opens the application in its own process; safe to run again.
var $name : Text:=Current process name
If ($name#"ChargePoint")
	var $id : Integer:=New process("APP_Start"; 0; "ChargePoint"; *)
	BRING TO FRONT($id)
	return
End if
SET MENU BAR(1)
// Builds the synthetic network only in an empty data file; existing records are never touched.
var $result : Object:=cs.Seeder.new(cs.Clock.me.now()).run()
If (Not($result.success))
	ALERT("The demonstration data could not be created:\n"+$result.message)
	return
End if
var $window : Integer:=Open form window("Shell"; Plain form window; Horizontally centered; Vertically centered)
SET WINDOW TITLE("ChargePoint"; $window)
DIALOG("Shell"; cs.Shell.new())
CLOSE WINDOW($window)
