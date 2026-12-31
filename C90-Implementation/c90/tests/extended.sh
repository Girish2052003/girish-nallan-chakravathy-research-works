#!/bin/sh
# Each setting runs the same complete deterministic exchange and failure tests.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -f "$work/kat"; rmdir "$work"' EXIT
mode=${1:-small}
cc=${CC:-cc}
set -- -std=c90 -pedantic-errors -Wall -Wextra -Werror -DCH_TEST_TINY
case "$mode" in
    checked)
        "$cc" -O3 "$@" single/chord_checked.c checked/test.c -o "$work/kat"
        "$work/kat" full
        exit 0 ;;
    small) set -- -O3 -DCH_SMALL "$@" ;;
    asan) set -- -O2 -g "$@" -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=all ;;
    i386) cc=${CC32:-$cc}; set -- -m32 -static -O3 "$@" ;;
    *) echo "Usage: sh tests/extended.sh [small|asan|i386|checked]" >&2; exit 2 ;;
esac
"$cc" "$@" chord.c action.c point.c field.c shake.c tests/kat.c -o "$work/kat"
if [ "$mode" = i386 ] && [ "${I386_RUNNER-qemu-i386}" != "" ]; then
    "${I386_RUNNER-qemu-i386}" "$work/kat" full
else
    "$work/kat" full
fi
