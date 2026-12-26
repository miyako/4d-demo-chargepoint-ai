// Append-only trail of business decisions. Nothing in the application edits or drops these records.
singleton Class constructor()

Function log($subject : Text; $id : Integer; $kind : Text; $detail : Text; $atMin : Integer; $actor : Text)
	var $e : cs.AuditEventEntity:=ds.AuditEvent.new()
	$e.subject:=$subject
	$e.subjectID:=$id
	$e.kind:=$kind
	$e.detail:=$detail
	$e.atMin:=$atMin
	$e.actor:=($actor="") ? Current system user : $actor
	cs.Db.me.save($e)
