#!/bin/sh
# Build the actual core and checked adapter together in a fresh directory.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -f "$work/test"; rmdir "$work"' EXIT
cc=${CC:-cc}
"$cc" --version | head -n 1
mode=${1:-light}
set -- -std=c90 -pedantic-errors -Wall -Wextra -Werror -DCH_TEST_TINY \
    chord.c action.c point.c field.c shake.c checked/checked.c checked/test.c
case "$mode" in
    full)
        "$cc" "$@" -O3 -o "$work/test"
        "$work/test" full ;;
    light)
        for width in -UCH_SMALL -DCH_SMALL; do
            echo "Optimized $width"
            "$cc" "$@" -O3 "$width" -o "$work/test"
            "$work/test" light
            echo "ASan UBSan $width"
            "$cc" "$@" -O1 -g "$width" -fno-omit-frame-pointer \
                -fsanitize=address,undefined -fno-sanitize-recover=all -o "$work/test"
            "$work/test" light
        done ;;
    *) exit 2 ;;
esac
