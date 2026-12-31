#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$1
export LEAN_PATH="$out"
lean --version
for proof in ../control/Control ../control/Sampling ../binary/Branches \
             TraceContract SpillLayout Refinement SamplingO3 Calls Nested Footprints
do
    base=$(basename "$proof")
    printf 'Checking %s.lean\n' "$base"
    lean -j1 -DwarningAsError=true --root="$PWD/$(dirname "$proof")" \
         -o "$out/$base.olean" "$proof.lean"
done
printf 'Checking BuildABI.lean\n'
lean -j1 -DwarningAsError=true --root="$out" -o "$out/BuildABI.olean" "$out/BuildABI.lean"
for mode in 32 16
do
    for unit in Chord Action Point Field Shake Memory Library
    do
        file=Build$mode$unit.lean
        printf 'Checking %s\n' "$file"
        lean -j1 -DwarningAsError=true --root="$out" -o "$out/Build$mode$unit.olean" "$out/$file"
    done
done
