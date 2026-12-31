#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
export LC_ALL=C
"${CBMC:-cbmc}" --version
"${GOTO_CC:-goto-cc}" --version | head -1
"${GOTO_INSTRUMENT:-goto-instrument}" --version
run() {
    "${GOTO_CC:-goto-cc}" -std=c90 "$@" -o program entry.c
    "${GOTO_INSTRUMENT:-goto-instrument}" --apply-loop-contracts program proof >instrument.log 2>&1 || {
        cat instrument.log >&2
        exit 1
    }
    timeout 600 "${CBMC:-cbmc}" proof --arrays-uf-always --bounds-check \
        --pointer-check --pointer-overflow-check $extra \
        --signed-overflow-check --unwinding-assertions --unwind 5 >out 2>&1
}

extra=--unsigned-overflow-check
for abi in 64 32; do
    set -- -m"$abi"
    if [ "$abi" = 32 ] && [ -n "${I386_HEADERS:-}" ]; then
        set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
    fi
    for name in ch_clear wipe finish pick keep; do
        python3 -IBS derive.py "$name" >"$work/entry.c"
        (
            cd "$work"
            case "$name" in
                finish|pick|keep)
                    rc=0
                    run "$@" || rc=$?
                    test "$rc" = 10
                    test "$(grep -c ': FAILURE' out)" = 1
                    case "$name" in
                        finish) wrap='0u - ok' ;;
                        *) wrap='0ul - (unsigned long int)(bit & 1u)' ;;
                    esac
                    grep -F "arithmetic overflow on unsigned - in $wrap: FAILURE" out
                    extra=
                    ;;
            esac
            run "$@" || { grep -E 'ERROR|FAILURE' out >&2; tail -4 out >&2; exit 1; }
            grep -qx 'VERIFICATION SUCCESSFUL' out
            if grep -Ei 'error|failurE|Warning' instrument.log; then exit 1; fi
            for property in 'invariant before entry' 'invariant is preserved' \
                        'decreases clause' 'is assignable' 'assertion pool\[observed\]'; do
                grep -q "$property.*: SUCCESS" out
            done
            printf '%s %s ' "$abi" "$name"
            grep -E '^\*\* 0 of [1-9][0-9]* failed' out
            sed -n 's/^\[\([^]]*\)\].*: SUCCESS$/\1/p' out | sort >properties
            count=$(awk '/^\*\* 0 of/ { print $4 }' out)
            test "$count" = "$(wc -l <properties)"
            printf '  properties '
            sha256sum properties | cut -d' ' -f1
        )
    done
done
# Counterexample on a disposable mutant shows that a skipped store cannot pass.
python3 -IBS derive.py ch_clear > "$work/entry.c"
cd "$work"
sed -i 's/\*q++ = 0;/\*q++ = 1;/' entry.c
rc=0
run -m64 || rc=$?
test "$rc" = 10
grep -q 'invariant is preserved: FAILURE' out
echo 'The nonzero store fails preservation as required.'
