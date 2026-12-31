#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
cp ../../../assurance/standalone/Wire.lean ../../../assurance/standalone/Chord.lean \
   ../../../assurance/standalone/Bridge.lean ../../../assurance/fields/Certificates.lean \
   ../../../assurance/codec/Append.lean ../../../assurance/codec/Pop.lean \
   ../../../assurance/codec/Pack.lean ../../../assurance/codec/Buffer.lean \
   ../arithmetic/Montgomery.lean ../limbs/Packed.lean ../limbs/Rows.lean \
   ../limbs/LimbScan.lean ./*.lean axioms.py "$work/"
cd "$work"
export LEAN_PATH="$work"
lean --version
set -- ByteMemory.lean AppendLoop.lean Serialization.lean Remainder.lean PopLoop.lean Layouts.lean CallModel.lean Salt.lean
: > full.log
for src in Wire.lean Chord.lean Bridge.lean Certificates.lean Append.lean Pop.lean \
           Pack.lean Buffer.lean Montgomery.lean Packed.lean Rows.lean LimbScan.lean "$@"; do
    echo "$src"
    lean -j1 -DwarningAsError=true -o "${src%.lean}.olean" "$src" > mod.log 2>&1 ||
        { cat mod.log; exit 1; }
    cat mod.log
    cat mod.log >> full.log
done
python3 -IBS axioms.py full.log "$@"
