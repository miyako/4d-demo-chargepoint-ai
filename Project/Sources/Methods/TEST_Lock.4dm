// Runs in a second process: holds a record the way another dispatcher's session would.
#DECLARE($class : Text; $id : Integer; $locked : 4D.Signal; $release : 4D.Signal)
var $t : 4D.Entity:=ds[$class].get($id)
Use ($locked)
	$locked.ok:=$t.lock().success
End use
$locked.trigger()
$release.wait(20)
$t.unlock()
KILL WORKER
