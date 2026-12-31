#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/decision.inc" "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
python3 -IBS extract.py > "$work/decision.inc"
sha256sum ../../chord.c ../../chord.h ../../internal.h ../../field.c ../../shake.h ../../checked/checked.h ../../checked/checked.c gate.c extract.py check.sh
(cd "$work"; sha256sum decision.inc)
for arch in LP64 ILP32; do
    case "$arch" in
      LP64) set -- --arch x86_64 --LP64 ;;
      ILP32)
        set -- --arch i386 --ILP32
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
        fi ;;
    esac
    for profile in 128 192 256; do
        "${CC:-cc}" -std=c90 -pedantic-errors -Wall -Wextra -Werror -fsyntax-only \
          -I"$work" -DPROFILE="$profile" gate.c
        for op in receiver sender honest; do
            echo "$arch $profile $op"
            if ! "$cb" "$@" -I"$work" -DPROFILE="$profile" gate.c \
              --function "${op}_case" --unwind 533 --unwinding-assertions \
              --bounds-check --pointer-check --pointer-overflow-check \
              --signed-overflow-check --div-by-zero-check --undefined-shift-check \
              --drop-unused-functions --slice-formula > "$work/log" 2>&1 ||
              ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log"; then
                cat "$work/log" >&2
                exit 1
            fi
            grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
        done
    done
done
