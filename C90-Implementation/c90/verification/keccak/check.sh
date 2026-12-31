#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work"/*.olean; rmdir "$work"' EXIT
python3 -IBS tables.py | cmp - ShakeTables.lean
export LEAN_PATH="$work"
lean --version
for path in ../lanes/Lanes ../../../assurance/standalone/Wire \
            ../../../assurance/standalone/Transcript ../../../assurance/standalone/Chord \
            ../../../assurance/standalone/Bridge ../../../assurance/standalone/Limits \
            ../../../assurance/standalone/API ShakeTables Keccak Sponge UseShake; do
    echo "$path.lean"
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" \
      -o "$work/${path##*/}.olean" "$path.lean"
done
echo "Keccak and sponge models checked."
