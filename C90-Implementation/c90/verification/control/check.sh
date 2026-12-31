#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -f "$out"/Control.olean "$out"/Sampling.olean && rmdir "$out"' EXIT
(cd ../.. && sha256sum -c "$here/Reviewed.sha256")
lean --version
export LEAN_PATH="$out"
for name in Control Sampling
do
    echo "Checking $name.lean"
    lean -j1 -DwarningAsError=true -o "$out/$name.olean" "$name.lean"
done
