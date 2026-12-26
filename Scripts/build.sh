#!/bin/sh
# Builds the compiled project file (.4DZ) in Data/build from a copy of the project, then runs the acceptance
# tests against it. A standalone application would also need the matching 4D Volume Desktop.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL4D="${TOOL4D:-/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d}"
APP="${FOURD_APP:-/Applications/4D 21.3 LTS (100719)/4D.app}"
B="$ROOT/Data/build"
rm -rf "$B" "$ROOT/Evidence/compiled-results.json"; mkdir -p "$B/Settings" "$B/out"
cp -R "$ROOT/Project" "$ROOT/Resources" "$B/"
cat > "$B/Settings/buildApp.4DSettings" <<X
<?xml version="1.0" encoding="UTF-8"?>
<Preferences4D><BuildApp><BuildApplicationName>ChargePoint</BuildApplicationName><BuildCompiled>True</BuildCompiled><IncludeAssociatedFolders>True</IncludeAssociatedFolders><BuildApplicationSerialized>False</BuildApplicationSerialized><BuildMacDestFolder>$B/out/</BuildMacDestFolder></BuildApp></Preferences4D>
X
open -n -a "$APP" --args --project "$B/Project/ChargePoint.4DProject" --dataless --skip-onstartup --startup-method=DEV_Build
for i in $(seq 1 60); do [ -f "$B/build-result.json" ] && break; sleep 1; done
C="$B/out/Compiled Database/ChargePoint"
[ -f "$C/ChargePoint.4DZ" ] || { echo "The build failed."; exit 1; }
mkdir -p "$C/Evidence" "$C/Data"
run() { "$TOOL4D" --project "$C/ChargePoint.4DZ" --data "$C/Data/test.4DD" --skip-onstartup "$@" 2>&1 | grep -E "^(ChargePoint|FAIL|ERROR)"; }
run --create-data --startup-method=TEST_Run
run --startup-method=TEST_Reopen
python3 - "$C/Evidence" "$ROOT/Evidence/compiled-results.json" <<'P'
import json, sys
o = {f: {k: json.load(open(f"{sys.argv[1]}/{f}.json"))[k] for k in ("passed", "total")} for f in ("test-results", "reopen-results")}
json.dump(o, open(sys.argv[2], "w"), indent=1); sys.exit(any(v["passed"] != v["total"] for v in o.values()))
P
