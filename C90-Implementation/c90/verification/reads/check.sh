#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/Checked*.lean "$out"/*.txt "$out"/*.tsv && rmdir "$out"' EXIT
(cd ../.. && sha256sum -c "$here/../trace/Reviewed.sha256")
(cd ../ranges && sha256sum -c Reviewed.sha256)
sha256sum -c Reviewed.sha256
python3 -IBS tests.py
python3 -IBS run_reads.py "$out" >"$out/Report.txt"
for file in Report.txt Bounds.tsv Loads.tsv Readers.tsv Sources.tsv Skipped.tsv Constants.tsv Directory.tsv \
            Routes.tsv Reach.tsv Later.tsv SetupReads.tsv Sequences.tsv BufferUses.tsv DataUses.tsv
do
    diff -u "$file" "$out/$file"
done
if ! ./proofs.sh "$out" > "$out/CHECKS.txt"
then
    cat "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
./arguments/check.sh
printf '%s\n' 'Replayed the conditional object read bounds and public input certificates.'
