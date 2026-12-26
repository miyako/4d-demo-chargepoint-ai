#!/bin/sh
# Compile, load every form, run the acceptance tests on a fresh data file, then reopen that file.
# Usage: Scripts/test.sh   (override the runtime with TOOL4D=/path/to/tool4d)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export TOOL4D="${TOOL4D:-/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d}"
P="$ROOT/Project/ChargePoint.4DProject"
"$ROOT/Scripts/compile.sh"
run() { "$TOOL4D" --project "$P" --data "$ROOT/Data/test/test.4DD" --skip-onstartup "$@" 2>&1 | grep -E "^(ChargePoint|FAIL|ERROR)" || true; }
rm -rf "$ROOT/Data/test"; mkdir -p "$ROOT/Data/test"
rm -f "$ROOT/Evidence/test-results.json" "$ROOT/Evidence/reopen-results.json"
run --create-data --startup-method=TEST_Run
run --startup-method=TEST_Reopen
python3 -c 'import json,sys
bad=0
for f in ("test-results","reopen-results"):
    r=json.load(open(sys.argv[1]+"/Evidence/"+f+".json")); bad+=r["failed"]
sys.exit(1 if bad else 0)' "$ROOT"
