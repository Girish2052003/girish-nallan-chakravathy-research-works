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
proof "$PWD" Windows
proof "$PWD" Arithmetic
fields=$(cd ../../../assurance/fields && pwd)
for module in Certificates OrderCheck Cyclic Plane Bound Sound FieldCertificates
do
    proof "$fields" "$module"
done
proof "$PWD" Setup
proof "$PWD" Widths
proof "$out" Ranges32
proof "$out" Ranges16
proof "$(cd ../../../assurance/standalone && pwd)" Wire
proof "$PWD" Emit
