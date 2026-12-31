#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$1
export LEAN_PATH="$out"
lean --version
lean -j1 -DwarningAsError=true Cursor.lean
for name in TraceContract SpillLayout Refinement Calls Nested
do
    lean -j1 -DwarningAsError=true --root="$PWD/../trace" \
      -o "$out/$name.olean" "../trace/$name.lean"
done
lean -j1 -DwarningAsError=true --root="$out" -o "$out/BuildABI.olean" "$out/BuildABI.lean"
for mode in 32 16
do
  for unit in Chord Action Point Field Shake Checked Tape Library
  do
    target=Build$mode$unit
    echo "$target"
    lean -j1 -DwarningAsError=true --root="$out" -o "$out/$target.olean" "$out/$target.lean"
  done
done
