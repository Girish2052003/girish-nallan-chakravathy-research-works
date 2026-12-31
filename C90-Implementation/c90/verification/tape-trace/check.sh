#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
trap 'exit 1' INT TERM HUP
(cd ../.. && sha256sum --quiet -c "$here/Reviewed.sha256")
python3 -IBS link.py "$out" >"$out/Report.txt"
diff -u Report.txt "$out/Report.txt"
if ! sh proofs.sh "$out" >"$out/CHECKS.txt"; then
    tail -50 "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
printf '%s\n' 'Both 53-function object graph proofs replayed under the tape callback contract.'
