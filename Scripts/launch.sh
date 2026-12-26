#!/bin/sh
# Starts ChargePoint the way a user does (database startup method, empty data file) and checks that its window appears.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${FOURD_APP:-/Applications/4D 21.3 LTS (100719)/4D.app}"
D="$ROOT/Data/launch"; rm -rf "$D"; mkdir -p "$D"
"$APP/Contents/MacOS/4D" --project "$ROOT/Project/ChargePoint.4DProject" --data "$D/data.4DD" --create-data >/dev/null 2>&1 &
PID=$!
cat > "$D/windows.swift" <<'S'
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] where w[kCGWindowOwnerPID as String] as? Int == pid {
  let b = w[kCGWindowBounds as String] as! [String: Any]; print("window", b["Width"]!, "x", b["Height"]!)
}
S
sleep 28; swift "$D/windows.swift" $PID; ls -l "$D/data.4DD" | awk '{print "data bytes", $5}'
kill $PID
