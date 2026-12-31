#!/bin/sh
# Compile all local dependencies in a private directory. Verify the
# existing extraction before using the public ladder value model.
set -eu
cd "$(dirname "$0")/../../../assurance/formal"
export LEAN_NUM_THREADS=${LEAN_NUM_THREADS:-2}
v=../../c90/verification
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean "$out"/LadderCode.lean "$out"/ArraySource.lean; rmdir "$out"' EXIT
python3 -B "$v/projective/derive.py" > "$out/LadderCode.lean"
cmp "$out/LadderCode.lean" "$v/projective/LadderCode.lean"
echo "The extracted ladder matches the reviewed model."
python3 -B "$v/abscissa/source.py" > "$out/ArraySource.lean"
cmp "$out/ArraySource.lean" "$v/abscissa/ArraySource.lean"
echo "The 90 normalized routine digests and all three digit translations match."
lake build Mathlib.GroupTheory.Perm.Cycle.Type Mathlib.GroupTheory.OrderOfElement \
    Mathlib.Data.Nat.Prime.Basic Mathlib.Algebra.Field.ZMod Mathlib.Data.ZMod.Units \
    Mathlib.Tactic.Ring Mathlib.Tactic.Abel Mathlib.Algebra.BigOperators.Ring.Finset >&2
lake env sh -ec '
    out=$1
    v=$2
    export LEAN_PATH="$out:$LEAN_PATH"
    lean --version
    compile() {
        echo "$1.lean"
        lean -j2 -DwarningAsError=true --root="$(dirname "$1")" \
            -o "$out/$(basename "$1").olean" "$1.lean"
    }
    compile ../fields/Certificates
    compile "$v/arithmetic/Montgomery"
    for m in Packed Rows Round Product Memory LimbScan Scalar Schoolbook Comparison; do
        compile "$v/limbs/$m"
    done
    for m in Order Collector Existence Traversal Coverage Enumeration Mixed Events Stopping CoordinatesScan; do
        compile "$v/validation/$m"
    done
    for m in OrderCheck Cyclic Plane Bound Sound FieldCertificates; do
        compile "../fields/$m"
    done
    compile Primality
    for m in RationalFibers Tangent ScanRepresentatives CertifiedScan; do
        compile "$v/geometry/$m"
    done
    compile Chord
    for m in Machine Encoding Digits Exponent Residues Character Profile DigitPower PublicBits Arrays Schedules; do
        compile "$v/limbs/$m"
    done
    for m in MontBridge FoldBridge Translation ApplyPad Concrete; do
        compile "$v/zmod/$m"
    done
    compile "$v/extract/Agreement"
    for m in Relation Alive LadderCode Ladder; do
        compile "$v/projective/$m"
    done
    for m in TangentsSecants Representation Doubling Differential Exceptional Consecutive \
        WordBits ScalarBits CurveTwist ProjectiveTraversal OrderLoop ProjectiveProfiles \
        ArrayChecks ArrayCurve ArrayLadder ArrayScalars ArrayCall ArrayState \
        ArrayCollect ArrayAttempt ArrayScan ArrayValidator ArrayProfiles \
        ArrayControl ArraySource ArrayFactors ArrayInitialization ArrayDeployment; do
        compile "$v/abscissa/$m"
    done
' sh "$out" "$v"
echo "All abscissa modules checked."
