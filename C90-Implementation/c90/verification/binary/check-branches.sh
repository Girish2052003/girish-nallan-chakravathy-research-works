#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/Slices.txt "$out"/*.olean && rmdir "$out"' EXIT
./check.sh
python3 -IBS slices.py > "$out/Slices.txt"
diff -u Slices.txt "$out/Slices.txt"
printf '%s\n' 'Both objects and both normalized branch sequences matched.'
lean --version
export LEAN_PATH="$out"
for file in ../control/Control ../control/Sampling Branches
do
    base=$(basename "$file")
    printf 'Checking %s.lean\n' "$base"
    lean -j1 -DwarningAsError=true --root="$here/$(dirname "$file")" \
      -o "$out/$base.olean" "$file.lean"
done
