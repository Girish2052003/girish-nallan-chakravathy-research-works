#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/Ranges*.lean "$out"/Report.txt "$out"/CHECKS.txt "$out"/Bands.tsv "$out"/Remaining.tsv "$out"/Slices.tsv "$out"/Coverage.tsv "$out"/Transfers.tsv "$out"/Setup.tsv "$out"/HelperBounds.tsv && rmdir "$out"' EXIT
(cd ../.. && sha256sum -c "$here/../trace/Reviewed.sha256")
sha256sum -c Reviewed.sha256
python3 -IBS tests.py
python3 -IBS build.py "$out" >"$out/Report.txt"
for file in Report.txt Bands.tsv Remaining.tsv Slices.tsv Coverage.tsv Transfers.tsv Setup.tsv HelperBounds.tsv
do
    diff -u "$file" "$out/$file"
done
if ! ./proofs.sh "$out" > "$out/CHECKS.txt"
then
    cat "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
printf '%s\n' 'Replayed the conditional object write ranges and Lean certificates.'
