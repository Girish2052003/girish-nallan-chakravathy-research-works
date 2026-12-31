#!/bin/sh
set -eu
out=
if [ "$#" -gt 0 ]; then
    [ "$#" -eq 1 ] || { echo "Usage: $0 [OLEAN_DIRECTORY]" >&2; exit 1; }
    mkdir -p "$1"
    out=$(CDPATH= cd -- "$1" && pwd)
fi
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP

cp ../../field.c ../../internal.h ../../chord.h "$work/"
cp ../arithmetic/Montgomery.lean "$work/"
cp ../../../assurance/fields/*.lean "$work/"
cp ./*.lean emit.sh extract.py schedule.c axioms.py "$work/"
cd "$work"
python3 -IBS extract.py
sh emit.sh > Generated.lean
cmp Generated.lean Schedules.lean
echo "The exported C schedules and contexts match Schedules.lean."

export LEAN_PATH="$work"
lean --version
set -- Packed.lean Rows.lean Round.lean Product.lean Memory.lean Machine.lean \
       Encoding.lean Exponent.lean Residues.lean Character.lean Profile.lean Schedules.lean \
       LimbScan.lean Scalar.lean Schoolbook.lean Comparison.lean Digits.lean DigitPower.lean \
       Doubling.lean PublicBits.lean Arrays.lean
: > full.log
for src in Certificates.lean Cyclic.lean OrderCheck.lean Plane.lean Bound.lean \
           Sound.lean FieldCertificates.lean Montgomery.lean "$@"; do
    echo "$src"
    lean -j1 -DwarningAsError=true -o "${src%.lean}.olean" "$src" > mod.log 2>&1 ||
        { cat mod.log; exit 1; }
    cat mod.log
    cat mod.log >> full.log
done
python3 -IBS axioms.py full.log "$@"
if [ -n "$out" ]; then
    cp ./*.olean "$out/"
fi
