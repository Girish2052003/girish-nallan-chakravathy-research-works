#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/Sites*.lean "$out"/*.txt "$out"/*.tsv && rmdir "$out"' EXIT
(cd ../../.. && sha256sum -c "$here/../../trace/Reviewed.sha256")
(cd ../../ranges && sha256sum -c Reviewed.sha256)
(cd .. && sha256sum -c Reviewed.sha256)
sha256sum -c Reviewed.sha256
python3 -IBS tests.py
python3 -IBS check_args.py "$out" >"$out/Report.txt"
for file in Report.txt Signature.tsv Calls.tsv Passed.tsv Variable.tsv Operands.tsv Cases.tsv Sized.tsv
do
    diff -u "$file" "$out/$file"
done
if ! ./proofs.sh "$out" > "$out/CHECKS.txt"
then
    cat "$out/CHECKS.txt" >&2
    exit 1
fi
diff -u CHECKS.txt "$out/CHECKS.txt"
printf '%s\n' 'Replayed the internal pointer transfer and width certificates.'
