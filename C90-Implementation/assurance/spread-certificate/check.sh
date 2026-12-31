#!/bin/sh
# Rebuild from the previously checked models and the same pinned toolchain.
set -eu
cd "$(dirname "$0")"
here=$(pwd)
cd ../formal
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean; rmdir "$out"' EXIT
export LEAN_NUM_THREADS="${LEAN_NUM_THREADS:-2}"
lake build Mathlib.Data.ZMod.Basic Mathlib.Tactic.Ring Mathlib.Tactic.Abel \
  Mathlib.Algebra.Order.Field.Basic Mathlib.Algebra.Order.Field.Rat \
  Mathlib.Algebra.BigOperators.Ring.Finset Mathlib.Data.Fintype.Vector \
  Mathlib.Data.Fintype.Pi Mathlib.Data.Nat.Squarefree Mathlib.Algebra.BigOperators.Fin
lake env sh -ec '
  out=$1
  here=$2
  export LEAN_PATH="$out:$LEAN_PATH"
  lean --version
  for path in Chord Wire Bridge ../sampling/Selection ../fields/Certificates \
    ../distributions/FiniteLaw ../distributions/Rejection ../distributions/Tapes \
    ../distributions/Uniformity ../distributions/Spread ../distributions/MessageDraw \
    ../distributions/Parameters
  do
    module=${path##*/}
    echo "Checking $path.lean"
    lean -DwarningAsError=true -j2 --root="$(dirname "$path")" -o "$out/$module.olean" "$path.lean"
  done
  for module in Generated ListedProducts IdealLaws LowBits ProfileSpread
  do
    echo "Checking $module.lean"
    lean -DwarningAsError=true -j2 --root="$here" -o "$out/$module.olean" "$here/$module.lean"
  done
' sh "$out" "$here"
echo "All Lean modules checked."
