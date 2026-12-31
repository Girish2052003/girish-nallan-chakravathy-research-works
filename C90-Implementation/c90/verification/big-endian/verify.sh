#!/bin/sh
# CBMC jobs on the production C sources under the big-endian s390x model.
set -eu
cd "$(dirname "$0")"
export LC_ALL=C
cbmc=${CBMC:-cbmc}
cc=${CC:-cc}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
log=$work/job.log

"$cbmc" --version
sha256sum ../../chord.h ../../internal.h ../../checked/checked.h ../../tape/tape.h \
    ../../field.c ../../tape/tape.c driver.c verify.sh

model() {
    "$cbmc" --arch s390x --LP64 "$order" --unsigned-char \
        --function "$entry" --unwind 505 --unwinding-assertions \
        --bounds-check --pointer-check --pointer-overflow-check \
        --signed-overflow-check --div-by-zero-check --undefined-shift-check \
        --drop-unused-functions --slice-formula -DBE_PROOF -DNBYTES="$n" \
        ${layout:+"$layout"} -I../.. driver.c "$@" > "$log" 2>&1
}

success() {
    model "$@" || { cat "$log" >&2; exit 1; }
    grep -Fxq 'Adding CPROVER library (s390x)' "$log"
    grep -Fq 'native big-endian bytes: SUCCESS' "$log"
    grep -Fq "$expected: SUCCESS" "$log"
    grep -E '^\*\* 0 of [1-9][0-9]* failed \(1 iterations\)$' "$log"
    grep -Fx 'VERIFICATION SUCCESSFUL' "$log"
}

reject() {
    code=0
    model "$@" || code=$?
    if [ "$code" -ne 10 ] || ! grep -Fq "$expected: FAILURE" "$log"; then
        cat "$log" >&2
        echo "Missing expected counterexample for $expected" >&2
        exit 1
    fi
    echo "$abi rejected altered $expected"
}

# The edits are confined to disposable copies. One swaps the output order.
# The other shortens the required message entropy by one candidate.
sed 's/out\[len - 1 - i\] = i < CH_LIMBS/out[i] = i < CH_LIMBS/' \
    ../../field.c > "$work/field.c"
sed 's/return s.m_bytes \* 256U/return s.m_bytes * 255U/' \
    ../../tape/tape.c > "$work/tape.c"

for abi in s390x s390x-small
do
    order=--big-endian
    layout=
    if [ "$abi" = s390x-small ]; then layout=-DCH_SMALL; fi
    "$cc" -std=c90 -pedantic-errors -Wall -Wextra -Werror -fsyntax-only \
        -DBE_PROOF -DNBYTES=498 ${layout:+"$layout"} -I../.. driver.c
    entry=sizes_case
    n=1
    expected='message tape size'
    echo "$abi sizes"
    success ../../field.c ../../tape/tape.c
    echo "$abi tiny-sizes"
    success -DCH_TEST_TINY ../../field.c ../../tape/tape.c
    reject -I../../tape ../../field.c "$work/tape.c"

    entry=codec_case
    for n in 0 1 2 4 32 38 52 65 66 97 98 129 130 131 132 133 194 250 258 374 498 499
    do
        expected='independent writer'
        echo "$abi $n"
        success ../../field.c
    done
    n=65
    expected='encoded byte'
    reject "$work/field.c"
    n=2
    order=--little-endian
    expected='native big-endian bytes'
    reject ../../field.c
    grep -Fq 'physical digit: FAILURE' "$log"
done
