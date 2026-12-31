#!/bin/sh
# Exercise the new adapter with the application's public KAT fixtures.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
mode=${1:-light}
set -- -std=c90 -pedantic-errors -Wall -Wextra -Werror -DCH_TEST_TINY
sh amalgamate.sh | cmp - ../single/chord_tape.c

testbuild() {
    label=$1
    shift
    echo "$label"
    "$@" -o "$work/driver"
    if [ "$label" = i386 ] && [ -n "${I386_RUNNER-qemu-i386}" ]; then
        "${I386_RUNNER-qemu-i386}" "$work/driver" "$mode" >"$work/current"
    else
        "$work/driver" "$mode" >"$work/current"
    fi
    if [ -f "$work/reference" ]; then
        cmp "$work/reference" "$work/current"
    else
        cp "$work/current" "$work/reference"
        cat "$work/current"
    fi
    echo "  passed"
}

testbuild gcc "${CC:-cc}" "$@" -O3 ../single/chord_tape.c test.c
testbuild clang-small "${CLANG:-clang-19}" "$@" -O3 -DCH_SMALL \
    ../field.c ../action.c ../point.c ../chord.c ../shake.c ../checked/checked.c tape.c test.c
testbuild sanitize "${CC:-cc}" "$@" -O2 -g -fno-omit-frame-pointer \
    -fsanitize=address,undefined -fno-sanitize-recover=all ../single/chord_tape.c test.c
testbuild i386 "${CC32:-cc}" "$@" -O3 -static -m32 ../single/chord_tape.c test.c
echo "All four $mode runs agreed."
