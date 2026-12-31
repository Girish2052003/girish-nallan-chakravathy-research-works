#!/bin/sh
# Pinned project and local import paths match the validator replay.
set -eu
cd "$(dirname "$0")/../../../assurance/formal"
export LEAN_NUM_THREADS=${LEAN_NUM_THREADS:-2}
lake build Mathlib.GroupTheory.Perm.Cycle.Type Mathlib.GroupTheory.OrderOfElement \
    Mathlib.Data.Nat.Prime.Basic Mathlib.Algebra.Field.ZMod Mathlib.Data.ZMod.Units \
    Mathlib.Tactic.Ring Mathlib.Algebra.BigOperators.Ring.Finset >&2
out=$(mktemp -d)
trap 'rm -f "$out"/*.olean; rmdir "$out"' EXIT
lake env sh -ec '
    out=$1
    export LEAN_PATH="$out:$LEAN_PATH"
    lean --version
    v=../../c90/verification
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
' sh "$out"
echo "All geometry modules checked."
