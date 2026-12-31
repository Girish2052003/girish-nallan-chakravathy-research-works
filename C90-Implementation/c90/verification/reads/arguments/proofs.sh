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
proof "$PWD/../../trace" TraceContract
proof "$PWD/../../trace" SpillLayout
proof "$PWD" Arguments
proof "$PWD" Variable
proof "$out" Sites32
proof "$out" Sites16
