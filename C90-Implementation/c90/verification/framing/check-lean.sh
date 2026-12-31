#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean; rmdir "$out"' EXIT
export LEAN_PATH="$out"
lean --version
for path in ../control/Control ../control/Sampling SamplerLoop; do
    echo "$path.lean"
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" -o "$out/${path##*/}.olean" "$path.lean"
done
echo "All sampler proofs checked."
