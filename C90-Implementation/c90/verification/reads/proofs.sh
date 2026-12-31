#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$1
export LEAN_PATH="$out"
lean --version
proof()
{
    echo "Checking $2.lean"
    lean -j1 -DwarningAsError=true --root="$1" -o "$out/$2.olean" "$1/$2.lean"
}
proof "$PWD/../trace" TraceContract
proof "$PWD/../trace" SpillLayout
proof "$PWD/../ranges" Windows
proof "$PWD/../ranges" Arithmetic
fields=$(cd ../../../assurance/fields && pwd)
for module in Certificates OrderCheck Cyclic Plane Bound Sound FieldCertificates
do
    proof "$fields" "$module"
done
proof "$PWD/../ranges" Setup
standalone=$(cd ../../../assurance/standalone && pwd)
codec=$(cd ../../../assurance/codec && pwd)
for module in Wire Chord Bridge
do
    proof "$standalone" "$module"
done
for module in Append Pop Pack Buffer
do
    proof "$codec" "$module"
done
proof "$PWD/../arithmetic" Montgomery
for module in Packed Rows LimbScan Scalar Round Product Memory Schoolbook Comparison
do
    proof "$PWD/../limbs" "$module"
done
for module in ByteMemory AppendLoop Serialization Remainder PopLoop Layouts CallModel
do
    proof "$PWD/../radix" "$module"
done
for module in Read PublicData Stability Header Routing Paths Rotations Finalize BufferSites Scalars Validation
do
    proof "$PWD" "$module"
done
proof "$out" Checked32
proof "$out" Checked16
proof "$PWD" During
