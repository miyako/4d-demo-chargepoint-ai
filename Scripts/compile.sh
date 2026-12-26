#!/bin/sh
# Compile the whole project and print compiler errors and warnings.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL4D="${TOOL4D:-/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d}"
rm -f "$ROOT/Evidence/compile.json"
"$TOOL4D" --project "$ROOT/Project/ChargePoint.4DProject" --startup-method=DEV_Compile --dataless --skip-onstartup >/dev/null 2>&1
# tool4d's exit status does not reflect the compiler result, so read the report.
python3 -c 'import json,sys
r=json.load(open(sys.argv[1])); e=r.get("errors",[])
for x in e: print("ERROR" if x.get("isError") else "warning", (x.get("code") or {}).get("path") or (x.get("code") or {}).get("methodName") or x.get("code"), "line", x.get("lineInFile", x.get("line")), x.get("message"))
print("compile:", "ok" if r["success"] else "FAILED", len(e), "messages"); sys.exit(0 if r["success"] else 1)' "$ROOT/Evidence/compile.json"
