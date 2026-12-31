#!/bin/sh
# The mathlib project is distinct from the Std-only Chord namespace.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/LadderCode.lean "$out"/Data.lean; rmdir "$out"' EXIT
v=$(cd ../../c90/verification && pwd)
python3 -B "$v/projective/derive.py" > "$out/LadderCode.lean"
cmp "$out/LadderCode.lean" "$v/projective/LadderCode.lean"
python3 -IBS "$v/visits/witness.py" > "$out/Data.lean"
cmp "$out/Data.lean" "$v/visits/Data.lean"
lake build Mathlib.Data.ZMod.Basic Mathlib.Tactic.Ring Mathlib.Tactic.Abel \
  Mathlib.Algebra.BigOperators.Group.Finset.Basic Mathlib.Algebra.Field.ZMod \
  Mathlib.Data.ZMod.Units Mathlib.Data.List.FinRange Mathlib.Algebra.BigOperators.Group.Finset.Piecewise
lake env sh -ec '
  out=$1
  v=$2
  export LEAN_PATH="$out:$LEAN_PATH"
  lean --version
  for path in ../fields/Certificates ../fields/OrderCheck ../fields/Cyclic ../fields/Plane \
    ../fields/Bound ../fields/Sound ../fields/FieldCertificates Primality Wire Chord Coordinates Bridge \
    "$v"/model/Schedule "$v"/model/Progress "$v"/extract/Agreement "$v"/completion/Carriers \
    "$v"/projective/Relation "$v"/projective/Alive "$v"/projective/LadderCode \
    "$v"/projective/Ladder "$v"/projective/Batch "$v"/projective/Preserve \
    "$v"/projective/Transport "$v"/projective/Steps "$v"/projective/Instance \
    "$v"/projective/Products "$v"/projective/Sequence "$v"/stack/Depth \
    "$v"/visits/Witness "$v"/visits/Reconstruct "$out"/Data
  do
    name=${path##*/}
    echo "Checking $name.lean"
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" -o "$out/$name.olean" "$path.lean"
  done
' sh "$out" "$v"
echo "All Lean modules checked."
