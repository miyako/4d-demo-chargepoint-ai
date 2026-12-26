// Works the dialogs, lists and double-clicks of the running window. Scripts/dialogs.sh starts it.
If (Current process name#"dialogs")
	var $id : Integer:=New process("DEV_Dialogs"; 0; "dialogs"; *)
	return
End if
ON ERR CALL("DEV_OnError")
SET MENU BAR(1)
var $prefs : 4D.File:=File("/PACKAGE/Data/dialogs/preferences.json")
cs.Prefs.me.use($prefs)
cs.Seeder.new(cs.Clock.me.now()).run()
var $shell : cs.Shell:=cs.Shell.new()
$shell.user:="controller"
$shell.capture:=cs.DialogCheck.new()
var $window : Integer:=Open form window("Shell"; Plain form window; 40; 60)
SET WINDOW TITLE("ChargePoint"; $window)
DIALOG("Shell"; $shell)
CLOSE WINDOW($window)
QUIT 4D
