#!/bin/sh
# Builds the site and prints /brochure to PDF with headless Chrome. Commit the PDF; the site serves it from public/.
set -e
cd "$(dirname "$0")/../site"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
npm run build >/dev/null
npx astro preview --port 4331 >/dev/null 2>&1 &
trap 'npx astro preview stop >/dev/null 2>&1 || true' EXIT
sleep 3
"$CHROME" --headless --disable-gpu --no-pdf-header-footer --virtual-time-budget=8000 \
	--print-to-pdf="$PWD/public/ChargePoint-brochure.pdf" http://localhost:4331/4d-demo-chargepoint-ai/brochure/ 2>/dev/null
pdfinfo public/ChargePoint-brochure.pdf | grep -E "Pages|File size" || true
