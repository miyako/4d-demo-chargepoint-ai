#!/bin/sh
# Runs ChargePoint in the full 4D application to make live API calls, sample PDFs, screenshots and posted clicks.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${FOURD_APP:-/Applications/4D 21.3 LTS (100719)/4D.app}"
# macOS delivers no clicks or keystrokes to 4D while the screen is locked, so those checks would fail.
ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes' && echo "WARNING: the screen is locked; the four click and keyboard checks will fail."
rm -rf "$ROOT/Data/capture"; mkdir -p "$ROOT/Data/capture"
rm -f "$ROOT/Evidence/capture-errors.log" "$ROOT/Evidence/gui-clicks.json" "$ROOT"/docs/screenshots/*.png
open -n -a "$APP" --args --project "$ROOT/Project/ChargePoint.4DProject" --data "$ROOT/Data/capture/data.4DD" --create-data --skip-onstartup --startup-method=DEV_Capture
for i in $(seq 1 50); do sleep 2; [ -f "$ROOT/Evidence/gui-clicks.json" ] && break; done
ls "$ROOT/docs/screenshots" | tr '\n' ' '; echo; cat "$ROOT/Evidence/gui-clicks.json"
if [ -f "$ROOT/Evidence/capture-errors.log" ]; then echo ERRORS; cut -c1-400 "$ROOT/Evidence/capture-errors.log" | sort | uniq -c | head -20; fi
