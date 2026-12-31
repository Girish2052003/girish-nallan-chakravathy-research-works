#!/bin/sh
# Replay the C-side call ordering and selection properties.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/calls.inc" "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
z3 --version
python3 -IBS extract.py > "$work/calls.inc"
sha256sum ../../action.c ../../field.c ../../point.c ../../internal.h ../../chord.h calls.c extract.py check-c.sh
(cd "$work"; sha256sum calls.inc)

verify() {
    "$cb" "$@" -I"$work" -D"$mode" calls.c --function "${op}_case" \
      --unwind "$loops" --unwinding-assertions --bounds-check --pointer-check \
      --pointer-overflow-check --signed-overflow-check --div-by-zero-check \
      --undefined-shift-check --drop-unused-functions --slice-formula > "$work/log" 2>&1
}

for abi in LP64 LP64-small ILP32; do
    for op in ratio curve pair quotient carriers slot ladder; do
        case "$abi" in
          LP64) set -- --arch x86_64 --LP64 ;;
          LP64-small) set -- --arch x86_64 --LP64 -DCH_SMALL ;;
          ILP32)
            set -- --arch i386 --ILP32
            if [ -n "${I386_HEADERS:-}" ]; then
                set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
            fi ;;
        esac
        mode=$(printf '%s' "$op" | tr '[:lower:]' '[:upper:]')
        echo "$abi $op"
        "${CC:-cc}" -std=c90 -pedantic-errors -Wall -Wextra -Werror -fsyntax-only \
          -I"$work" -D"$mode" calls.c
        case "$op" in
            ratio) loops=12 ;;
            curve) loops=4 ;;
            pair|quotient) loops=4; set -- "$@" --z3 --no-array-field-sensitivity ;;
            *) loops=67 ;;
        esac
        if ! verify "$@" || ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log"; then
            cat "$work/log" >&2
            exit 1
        fi
        grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
    done
done

# Change the first addition in twice only in the temporary C file.
# Require this exact operator assertion to fail, rejecting tool errors.
python3 -IBS - "$work/calls.inc" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
src = path.read_bytes()
start = src.index(b'static void twice(')
stop = src.index(b'\n}\n', start)
target = b'ch_add(c, &u, &p->x, &p->z);'
if src[start:stop].count(target) != 1:
    raise ValueError('control site')
path.write_bytes(src[:start] + src[start:stop].replace(target, target.replace(b'ch_add', b'ch_sub')) + src[stop:])
PY
op=pair
mode=PAIR
loops=4
status=0
verify --arch x86_64 --LP64 --z3 --no-array-field-sensitivity --property reply.assertion.3 || status=$?
if [ "$status" -ne 10 ] || ! grep -Fq 'logbook[cursor].op == op: FAILURE' "$work/log"; then
    cat "$work/log" >&2
    exit 1
fi
echo 'CBMC rejected the altered doubling operator at the expected assertion.'
