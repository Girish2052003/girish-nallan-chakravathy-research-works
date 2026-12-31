#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/Build*.lean "$out"/Report.txt "$out"/CHECKS.txt "$out"/Ranges.tsv && rmdir "$out"' EXIT
(cd ../.. && sha256sum -c "$here/Reviewed.sha256")
python3 -IBS run.py "$out" >"$out/Report.txt"
diff -u Ranges.tsv "$out/Ranges.tsv"
diff -u Report.txt "$out/Report.txt"
printf '%s\n' 'Rebuilt both object sets and matched every dependency and proof digest.'
if ! ./proofs.sh "$out" >"$out/CHECKS.txt"
then
    cat "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
printf '%s\n' 'Replayed the Lean trace and layout certificates under the documented contracts.'
