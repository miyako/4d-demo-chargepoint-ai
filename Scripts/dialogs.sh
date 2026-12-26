#!/bin/sh
# Runs the dialog and double-click checks in the full 4D application, on their own data file.
# Needs an unlocked screen; it keeps 4D in front for about two minutes. SHOTS=folder also saves pictures of the dialogs.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${FOURD_APP:-/Applications/4D 21.3 LTS (100719)/4D.app}"
rm -rf "$ROOT/Data/dialogs"; mkdir -p "$ROOT/Data/dialogs"
rm -f "$ROOT/Evidence/capture-errors.log" "$ROOT/Evidence/dialogs.json"
open -n -a "$APP" --args --project "$ROOT/Project/ChargePoint.4DProject" --data "$ROOT/Data/dialogs/data.4DD" --create-data --skip-onstartup --startup-method="${METHOD:-DEV_Dialogs}"
n=0
for i in $(seq 1 700); do
	[ -f "$ROOT/Evidence/dialogs.json" ] && break
	PID="$(pgrep -f -- "--project $ROOT/Project/ChargePoint.4DProject" | head -1)"
	[ -n "$PID" ] && [ $((i % 5)) = 0 ] && osascript -l JavaScript -e "ObjC.import('AppKit'); var a = $.NSRunningApplication.runningApplicationWithProcessIdentifier($PID); if (!a.isNil() && !a.active) a.activateWithOptions(2)" >/dev/null 2>&1
	if [ -f "$ROOT/Data/dialogs/open.txt" ]; then
		n=$((n + 1)); [ -n "$SHOTS" ] && { screencapture -x -R40,60,1360,840 "$SHOTS/$n.png"; cat "$ROOT/Data/dialogs/open.txt" >> "$SHOTS/names.txt"; echo >> "$SHOTS/names.txt"; }
		rm -f "$ROOT/Data/dialogs/open.txt"
	fi
	sleep 0.1
done
python3 - "$ROOT/Evidence/dialogs.json" <<'P'
import json, sys
r = json.load(open(sys.argv[1]))
for x in r: print("ok  " if x["passed"] else "FAIL", x["action"], "|", x["result"])
print(sum(x["passed"] for x in r), "of", len(r))
P
[ -f "$ROOT/Evidence/capture-errors.log" ] && { echo ERRORS; cut -c1-400 "$ROOT/Evidence/capture-errors.log" | sort | uniq -c | head -20; }
