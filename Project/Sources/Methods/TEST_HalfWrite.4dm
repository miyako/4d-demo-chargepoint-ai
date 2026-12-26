// Writes two records and then fails, to prove that Db.atomic leaves neither behind.
#DECLARE($connector : cs.ConnectorEntity) : Object
cs.Audit.me.log("Test"; 1; "Test"; "must be rolled back"; 1; "test")
cs.Network.me.setStatus($connector; "Offline"; "must be rolled back"; 1; "test")
throw(1999; "Deliberate failure after two writes")
