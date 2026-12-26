// Runs in a second process: holds a technician record the way another dispatcher's session would.
#DECLARE($id : Integer; $locked : 4D.Signal; $release : 4D.Signal)
var $t : cs.TechnicianEntity:=ds.Technician.get($id)
Use ($locked)
	$locked.ok:=$t.lock().success
End use
$locked.trigger()
$release.wait(20)
$t.unlock()
KILL WORKER
