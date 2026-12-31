#!/bin/sh
# Full C90 tape model checks. Keep proof failures distinct from rejection tests.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
solver=${CBMC:-cbmc}
"$solver" --version
z3 -version
mkdir -p "$work/tape" "$work/checked"
cp model.c tape.c tape.h "$work/tape/"
cp ../field.c ../internal.h ../chord.h "$work/"
cp ../checked/checked.h "$work/checked/"
cd "$work/tape"
export LC_ALL=C

run() {
    width=$1
    entry=$2
    if [ "$width" = 32 ]; then set -- --arch i386 --ILP32; else set -- --arch x86_64 --LP64; fi
    set -- "$@" --c89 --unwinding-assertions --bounds-check \
        --pointer-check --pointer-overflow-check --signed-overflow-check \
        --unsigned-overflow-check --div-by-zero-check --undefined-shift-check \
        --drop-unused-functions --slice-formula --function "$entry" --unwind 260
    if [ "$width" = 32 ] && [ -n "${I386_HEADERS:-}" ]; then
        set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
    fi
    if [ "$entry" = read_step ]; then
        set -- "$@" --z3
    fi
    timeout 240 "$solver" "$@" model.c >out 2>&1
}

for abi in 64 32; do
    for target in sizes position read_step keygen encaps; do
        run "$abi" "$target" || { cat out >&2; exit 1; }
        grep -qx 'VERIFICATION SUCCESSFUL' out
        if grep -Eq 'ERROR|FAILURE|WARNING|unwinding assertion loop [0-9]+: FAILURE' out; then
            cat out >&2
            exit 1
        fi
        printf '%s %s ' "$abi" "$target"
        grep -E '^\*\* 0 of [1-9][0-9]* failed' out
        sed -n 's/^\[\([^]]*\)\].*: SUCCESS$/\1/p' out | sort >properties
        count=$(awk '/^\*\* 0 of/ { print $4 }' out)
        test "$count" = "$(wc -l <properties)"
        printf '  properties '
        sha256sum properties | cut -d' ' -f1
    done
done
# Only a disposable source copy is modified. An off-by-one advance must fail.
sed -i 's/cursor->next += n;/cursor->next += n - 1;/' tape.c
rc=0
run 64 read_step || rc=$?
test "$rc" = 10
grep -q 'assertion r.next == .*: FAILURE' out
echo 'Rejected a cursor that advances one byte too little.'
