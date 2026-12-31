#!/bin/sh
# Replay with the Lean 4.19.0 toolchain. No package retrieval or native_decide.
set -eu
cd "$(dirname "$0")"
d=$(mktemp -d)
trap 'rm -f "$d"/*.olean; rmdir "$d"' EXIT
export LEAN_PATH="$d"
lean --version
for module in Certificates OrderCheck Cyclic Plane Bound Sound FieldCertificates; do
    echo "$module.lean"
    lean -DwarningAsError=true -j2 -o "$d/$module.olean" "$module.lean"
done
echo "All Lean modules checked."
