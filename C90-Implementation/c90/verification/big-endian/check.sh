#!/bin/sh
# Native little-endian LP64 versus static big-endian s390x Linux binaries.
set -eu
cd "$(dirname "$0")"
export LC_ALL=C
host=${CC:-cc}
cross=${BE_CC:-s390x-linux-gnu-gcc-14}
runner=${BE_RUN:-qemu-s390x}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$work/objects"

"$host" --version | head -1
"$cross" --version | head -1
"$runner" --version | head -1
python3 --version
sha256sum ../../chord.h ../../internal.h ../../shake.h ../../checked/checked.h \
    ../../tape/tape.h ../../field.c ../../point.c ../../action.c ../../shake.c \
    ../../chord.c ../../checked/checked.c ../../tape/tape.c ../../demo.c \
    ../../amalgamate.sh ../../checked/amalgamate.sh ../../tape/amalgamate.sh \
    ../../single/chord_tape.c ../../tests/kat.c ../../tests/vectors.h \
    ../../checked/test.c ../../tape/test.c ../../tests/check_tiny_field.c \
    ../../tests/codec.c driver.c reference.py check.sh
sh ../../tape/amalgamate.sh > "$work/single.c"
cmp ../../single/chord_tape.c "$work/single.c"

for mode in production tiny
do
    python3 -IBS reference.py "$mode" > "$work/$mode.bin"
    printf 'Transcript %s %s bytes SHA256 %s\n' "$mode" \
        "$(wc -c < "$work/$mode.bin")" "$(sha256sum "$work/$mode.bin" | cut -d' ' -f1)"
done

# Copy the fixtures with their original include structure. Change exactly
# the first byte of the tiny shared key for three independent failure checks.
bad=$work/wrong
mkdir "$bad" "$bad/tests" "$bad/tape" "$bad/checked"
cp ../../chord.h "$bad/"
cp ../../tests/kat.c "$bad/tests/"
cp ../../tape/test.c ../../tape/tape.h "$bad/tape/"
cp ../../checked/test.c ../../checked/checked.h "$bad/checked/"
sed '/^static const unsigned char key_0\[\] = {/ { n; s/0xe2,/0xe3,/; }' \
    ../../tests/vectors.h > "$bad/tests/vectors.h"
sed 's/out\[len - 1 - i\] = i < CH_LIMBS/out[i] = i < CH_LIMBS/' \
    ../../field.c > "$bad/field.c"

compile() {
    "$compiler" -std=c90 -pedantic-errors -Wall -Wextra -Werror -O2 \
        -I../.. -DEXPECT_BIG="$big" "$layout" ${link:+"$link"} "$@"
}

execute() {
    if [ "$big" = 1 ]; then
        readelf -hlW "$1" > "$work/elf.txt"
        grep -Eq 'Class: +ELF64$' "$work/elf.txt" || exit 1
        grep -Eq 'Data: .*big endian$' "$work/elf.txt" || exit 1
        grep -Eq 'Machine: +IBM S/390$' "$work/elf.txt" || exit 1
        if grep -Eq '^ +(INTERP|DYNAMIC) ' "$work/elf.txt"; then exit 1; fi
        "$runner" "$@"
    else
        "$@"
    fi
}

reject() {
    expected=$1
    shift
    code=0
    execute "$@" > "$work/out" 2> "$work/err" || code=$?
    if [ "$code" -ne 1 ] || ! grep -Fq "$expected" "$work/err"; then
        cat "$work/err" >&2
        echo "Missing expected failure for $expected" >&2
        exit 1
    fi
}

for target in native s390x
do
    case $target in
        native) compiler=$host; link=; big=0 ;;
        s390x) compiler=$cross; link=-static; big=1 ;;
    esac
    for width in 32 16
    do
        layout=-UCH_SMALL
        if [ "$width" = 16 ]; then layout=-DCH_SMALL; fi
        compile -UCH_TEST_TINY driver.c ../../single/chord_tape.c -o "$work/production"
        execute "$work/production" > "$work/observed"
        cmp "$work/production.bin" "$work/observed"
        echo "$target $width production amalgamation matched"

        for unit in field point action shake checked/checked tape/tape
        do
            compile -DCH_TEST_TINY -c "../../$unit.c" -o "$work/objects/${unit##*/}.o"
        done
        compile -DCH_TEST_TINY driver.c "$work/objects/"*.o -o "$work/tiny"
        execute "$work/tiny" > "$work/observed"
        cmp "$work/tiny.bin" "$work/observed"
        echo "$target $width split tiny-enabled matched"

        compile -DCH_TEST_TINY ../../tests/check_tiny_field.c "$work/objects/field.o" -o "$work/field"
        execute "$work/field" > "$work/field.txt"
        if [ "$big" = 1 ]; then
            cmp "$work/field-$width.txt" "$work/field.txt"
            cat "$work/field.txt"
        else
            cp "$work/field.txt" "$work/field-$width.txt"
        fi
        echo "$target $width exhaustive tiny field passed"

        # The driver includes tests/codec.c and thus chord.c. The stand-alone
        # suites below link the unmodified chord.c object instead.
        compile -DCH_TEST_TINY -c ../../chord.c -o "$work/chord.o"
        for suite in tests/kat checked/test tape/test
        do
            compile -DCH_TEST_TINY "../../$suite.c" "$work/chord.o" "$work/objects/"*.o -o "$work/suite"
            execute "$work/suite" light > "$work/output"
            baseline=$work/${suite%/*}.log
            if [ "$target $width" = 'native 32' ]; then
                cp "$work/output" "$baseline"
                cat "$baseline"
            else
                cmp "$baseline" "$work/output"
            fi
            echo "$target $width $suite light passed"
            if [ "$big" = 1 ]; then
                compile -DCH_TEST_TINY "$bad/$suite.c" "$work/chord.o" "$work/objects/"*.o -o "$work/control"
                case $suite in
                    tests/kat) key='memcmp(send,v->key,v->k)' ;;
                    *) key='memcmp(b.key, v->key, v->k)' ;;
                esac
                reject "$key" "$work/control" light
                echo "$target $width $suite rejected altered tiny key"
            fi
        done

        if [ "$big" = 1 ]; then
            compile -DCH_TEST_TINY -c "$bad/field.c" -o "$work/objects/field.o"
            compile -DCH_TEST_TINY driver.c "$work/objects/"*.o -o "$work/control"
            reject 'check failed: encoded byte' "$work/control"
            echo "$target $width rejected reversed writer"
        fi
    done
done
