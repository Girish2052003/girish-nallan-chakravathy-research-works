#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$1
export LEAN_PATH="$out"
lean --version
for proof in TraceContract SpillLayout Refinement Calls Nested
do
    printf 'Checking %s.lean\n' "$proof"
    lean -j1 -DwarningAsError=true --root="$PWD/../trace" \
        -o "$out/$proof.olean" "../trace/$proof.lean"
done
printf 'Checking Finish.lean\n'
lean -j1 -DwarningAsError=true Finish.lean
for proof in BuildABI Wrapper32 Wrapper16
do
    printf 'Checking %s.lean\n' "$proof"
    lean -j1 -DwarningAsError=true --root="$out" \
         -o "$out/$proof.olean" "$out/$proof.lean"
done
