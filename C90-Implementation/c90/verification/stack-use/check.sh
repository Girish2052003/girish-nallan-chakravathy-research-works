#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work"/*.olean "$work"/Limits.lean "$work"/Sites.tsv "$work"/Report.txt; rmdir "$work"' EXIT
sha256sum --quiet -c Reviewed.sha256
python3 -IBS derive.py "$work" > "$work/Report.txt"
for path in Limits.lean Sites.tsv Report.txt; do
    diff -u "$path" "$work/$path"
done
export LEAN_PATH="$work"
lean --version
for path in ../stack/Depth Budget Limits; do
    echo "Checking ${path##*/}.lean"
    lean -j1 -DwarningAsError=true --root="$(dirname "$path")" -o "$work/${path##*/}.olean" "$path.lean"
done
