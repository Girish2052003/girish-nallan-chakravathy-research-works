#!/bin/sh
set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d)
trap 'rm -f "$dir"/*.olean "$dir"/dump "$dir"/Observed.lean; rmdir "$dir"' EXIT
{
    echo 'import Context'
    echo 'namespace Chord.C90.Context'
    echo 'open Chord.Layout'
    echo 'set_option maxRecDepth 8192'
    echo 'set_option maxHeartbeats 2000000'
    for mode in -UCH_SMALL -DCH_SMALL
    do
        ${CC:-cc} -O3 -std=c90 -pedantic-errors -Wall -Wextra -Werror -DCH_TEST_TINY "$mode" \
            export.c ../../field.c -o "$dir/dump"
        "$dir/dump"
    done
    echo 'end Chord.C90.Context'
} > "$dir/Observed.lean"
if [ "${1:-}" = --export ]; then cat "$dir/Observed.lean"; exit 0; fi
cmp "$dir/Observed.lean" Observed.lean
export LEAN_PATH="$dir"
lean --version
for path in ../../../assurance/standalone/Wire ../../../assurance/standalone/Chord ../../../assurance/standalone/Bridge ../../../assurance/standalone/Transcript ../../../assurance/standalone/Limits Montgomery Context Observed
do
    name=${path##*/}
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" -o "$dir/$name.olean" "$path.lean"
done
