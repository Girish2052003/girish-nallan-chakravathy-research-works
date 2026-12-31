#!/bin/sh
set -eu
cd "$(dirname "$0")"
d=$(mktemp -d)
trap 'rm -f "$d"/*.olean; rmdir "$d"' EXIT
export LEAN_PATH="$d"
lean --version
for module in Wire Chord Bridge Transcript; do
    echo "../standalone/$module.lean"
    lean --root=../standalone -DwarningAsError=true -j2 -o "$d/$module.olean" "../standalone/$module.lean"
done
for module in Append Pop Pack Buffer Input; do
    echo "$module.lean"
    lean -DwarningAsError=true -j2 -o "$d/$module.olean" "$module.lean"
done
echo "All Lean modules checked."
