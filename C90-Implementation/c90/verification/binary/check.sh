#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
report=$(mktemp)
trap 'rm -f "$report"' EXIT
(cd ../.. && sha256sum -c "$here/Reviewed.sha256")
python3 -IBS audit.py > "$report"
diff -u Report.txt "$report"
printf '%s\n' 'Recorded analysis reproduced. Review unresolved sites in Report.txt.'
