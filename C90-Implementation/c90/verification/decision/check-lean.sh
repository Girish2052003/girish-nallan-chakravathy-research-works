#!/bin/sh
set -eu
cd "$(dirname "$0")"
d=$(mktemp -d)
trap 'rm -f "$d"/*.olean; rmdir "$d"' EXIT
export LEAN_PATH="$d"
lean --version
for path in ../../../assurance/standalone/Chord ../control/Control ../exchange/Bounded Gates
do
    name=${path##*/}
    echo "Checking $name.lean"
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" -o "$d/$name.olean" "$path.lean"
done
