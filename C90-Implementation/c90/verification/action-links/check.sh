#!/bin/sh
# Fresh Lean replay with one worker. All source inputs come from this tree.
set -eu
here=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
v=$(dirname "$here")
formal=$v/../../assurance/formal
cd "${ACTION_LAKE_DIR:-$formal}"
for f in lakefile.toml lake-manifest.json lean-toolchain; do cmp "$formal/$f" "$f"; done
export LEAN_NUM_THREADS=1
out=$(mktemp -d)
neg=$out/negative
mkdir "$neg"
cleanup() {
  rm -f "$out"/*.olean "$out"/*.lean "$neg"/*.olean "$neg"/*.lean "$neg"/control.log
  rmdir "$neg" "$out"
}
trap cleanup EXIT
for part in 'projective/derive.py LadderCode' 'abscissa/source.py ArraySource' \
            'action-links/source.py ActionSource'; do
  set -- $part
  python3 -IB "$v/$1" > "$out/$2.lean"
  cmp "$out/$2.lean" "$v/${1%/*}/$2.lean"
  echo "$2.lean matches all source translations."
done
python3 -IB "$here/controls.py" "$neg/ActionSource.lean"
(cd "$v/keccak"; python3 -IBS tables.py > "$out/ShakeTables.lean"; cmp "$out/ShakeTables.lean" ShakeTables.lean)
echo "ShakeTables.lean matches SHAKE tables."
lake build Mathlib.GroupTheory.Perm.Cycle.Type Mathlib.GroupTheory.OrderOfElement \
    Mathlib.Data.Nat.Prime.Basic Mathlib.Algebra.Field.ZMod Mathlib.Data.ZMod.Units \
    Mathlib.Tactic.Ring Mathlib.Tactic.Abel Mathlib.Algebra.BigOperators.Ring.Finset \
    Mathlib.Data.List.FinRange Mathlib.Algebra.BigOperators.Group.Finset.Piecewise >&2
lake env sh -ec '
  out=$1
  v=$2
  formal=$v/../../assurance/formal
  neg=$out/negative
  export LEAN_PATH="$out:$LEAN_PATH"
  lean --version
  compile() {
    echo "$2.lean"
    lean -j1 -DwarningAsError=true --root="$1" -o "$out/$2.olean" "$1/$2.lean"
  }
  group() {
    dir=$1
    shift
    for m in "$@"; do compile "$dir" "$m"; done
  }
  group "$formal/../fields" Certificates OrderCheck Cyclic Plane Bound Sound FieldCertificates
  group "$formal" Primality Chord
  group "$v/arithmetic" Montgomery
  group "$v/limbs" Packed Rows Round Product Memory LimbScan Scalar Schoolbook Comparison \
      Machine Encoding Digits Exponent Residues Character Profile DigitPower PublicBits Arrays Schedules
  group "$v/validation" Order Collector Existence Traversal Coverage Enumeration Mixed Events Stopping CoordinatesScan
  group "$v/geometry" RationalFibers Tangent ScanRepresentatives CertifiedScan
  group "$v/zmod" MontBridge FoldBridge Translation ApplyPad Concrete
  group "$v/model" Schedule Progress
  group "$v/extract" Agreement
  group "$v/completion" Carriers
  group "$v/projective" Relation Alive LadderCode Ladder Batch Preserve Transport Steps Instance Sequence
  group "$v/abscissa" TangentsSecants Representation Doubling Differential Exceptional Consecutive \
      WordBits ScalarBits CurveTwist ProjectiveTraversal OrderLoop ProjectiveProfiles \
      ArrayChecks ArrayCurve ArrayLadder ArrayScalars ArrayCall ArrayState \
      ArrayCollect ArrayAttempt ArrayScan ArrayValidator ArrayProfiles \
      ArrayControl ArraySource ArrayFactors ArrayInitialization ArrayDeployment
  group "$v/action-links" ActionWords ActionSource Wiring Quotient PrivateLadder Slot ActionFactors ActionVisits \
      FinishCurve Orientation PointBytes PointParam ActionBatch IndexPlan ActionRun ActionEnd ActionProfiles \
      KernelGeometry DegreeLaw PadBridge SlotGeometry Torsion Propagation
  group "$v/lanes" Lanes
  group "$formal/../standalone" Wire Transcript
  group "$v/keccak" ShakeTables Keccak Sponge
  group "$v/action-links" PointWrite PointFeed
  export LEAN_PATH="$neg:$LEAN_PATH"
  lean -j1 -DwarningAsError=true --root="$neg" -o "$neg/ActionSource.olean" "$neg/ActionSource.lean"
  if lean -j1 -DwarningAsError=true --root="$v/action-links" "$v/action-links/Quotient.lean" \
      > "$neg/control.log" 2>&1; then
    echo "The altered denominator incorrectly passed." >&2
    exit 1
  fi
  grep -q "error: application type mismatch" "$neg/control.log"
  grep -q "encoded_mul" "$neg/control.log"
  echo "Lean rejected the altered denominator in the product proof."
' sh "$out" "$v"
echo "Private action digit refinement checked."
