#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/*.lean "$out"/Report.txt "$out"/CHECKS.txt && rmdir "$out"' EXIT
(cd ../.. && sha256sum -c "$here/Reviewed.sha256")
python3 -IBS audit.py "$out" >"$out/Report.txt"
diff -u Report.txt "$out/Report.txt"
if ! ./proofs.sh "$out" >"$out/CHECKS.txt"
then
    cat "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
printf '%s\n' 'Checked both wrapper configurations and replayed all local proofs.'
