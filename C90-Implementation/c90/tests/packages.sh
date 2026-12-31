#!/bin/sh
# Check distribution forms without reusing build products or modifying a checkout.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
mkdir -p "$work/tape" "$work/single" "$work/checked" "$work/tests"
cp ./*.c ./*.h Makefile amalgamate.sh "$work/"
cp single/*.c "$work/single/"
cp checked/checked.h checked/checked.c checked/test.c checked/amalgamate.sh "$work/checked/"
cp tape/tape.c tape/tape.h tape/test.c tape/amalgamate.sh "$work/tape/"
cp tests/kat.c tests/vectors.h "$work/tests/"
cd "$work"
export LC_ALL=C
cc=${CC:-cc}
"$cc" --version | head -1
"$cc" -dumpmachine
make -s CC="$cc" check
names() {
    nm -g --defined-only "$1" > list
    awk '$2 == "T" { print $3 }' list | sort
}
for form in bounded checked tape; do
    case "$form" in
      bounded) library=libchord.a ;;
      tape) library=libchord-tape.a ;;
      checked) library=libchord-checked.a ;;
    esac
    "$cc" -std=c90 -pedantic-errors -Wall -Wextra -Werror -O3 \
        -c "single/chord_$form.c" -o "$form.o"
    names "$library" > archive.txt
    names "$form.o" > single.txt
    diff -u archive.txt single.txt
    for name in ch_get_sizes ch_keygen ch_encaps ch_decaps ch_clear; do
        grep -qx "$name" archive.txt
    done
    if [ "$form" != bounded ]; then
        for name in ch_checked_keygen ch_checked_encaps ch_checked_decaps; do
            grep -qx "$name" archive.txt
        done
    fi
    if [ "$form" = tape ]; then
        for name in ch_tape_keygen ch_tape_encaps ch_tape_keygen_bytes ch_tape_encaps_bytes; do
            grep -qx "$name" archive.txt
        done
        "$cc" -std=c90 -pedantic-errors -Wall -Wextra -Werror -O3 \
            tape/test.c "$library" -o tape-archive
        ./tape-archive archive
    fi
    echo "$form public function names agree"
done
"$cc" -std=c90 -pedantic-errors -Wall -Wextra -Werror -O3 -DCH_TEST_TINY \
    -DCH_SMALL single/chord_checked.c checked/test.c -o small
./small light
echo "Archive and single-file checks completed."
