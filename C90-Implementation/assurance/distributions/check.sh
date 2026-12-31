#!/bin/sh
# Use the parent project's pinned Lean and Mathlib versions. No local
# module is reused between runs.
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
  Mathlib.Data.Fintype.Pi Mathlib.Data.Fintype.Sum Mathlib.Data.Real.Basic Mathlib.Data.Real.Sqrt \
  Mathlib.Data.Rat.Cast.Order Mathlib.Data.Rat.Cast.Lemmas \
  Mathlib.Tactic.Linarith Mathlib.Tactic.Positivity.Basic
lake env sh -ec '
  out=$1
  here=$2
  export LEAN_PATH="$out:$LEAN_PATH"
  lean --version
  for path in Chord Wire Bridge ../sampling/Selection ../fields/Certificates ../standalone/Transcript ../codec/Append ../codec/Pop
  do
    module=${path##*/}
    echo "Checking $path.lean"
    lean -DwarningAsError=true -j2 --root="$(dirname "$path")" -o "$out/$module.olean" "$path.lean"
  done
  for module in FiniteLaw Rejection Tapes Uniformity Spread IdealTable MessageDraw \
    FOPremises KeyCoupling Parameters RawBytes TaggedStreams Conditioning Experiment Initialization VerifiedInputs HHMClassical HHMQuantum ProfileBounds
  do
    echo "Checking $module.lean"
    lean -DwarningAsError=true -j2 --root="$here" -o "$out/$module.olean" "$here/$module.lean"
  done
' sh "$out" "$here"
echo "All Lean modules checked."
