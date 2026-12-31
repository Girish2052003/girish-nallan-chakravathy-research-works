#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
sha256sum ../chord.h ../internal.h ../field.c checked.h checked.c model.c verify.sh
for arch in LP64 ILP32; do
    case "$arch" in
      LP64) set -- --arch x86_64 --LP64 ;;
      ILP32)
        set -- --arch i386 --ILP32
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
        fi ;;
    esac
    for op in decaps keygen encaps; do
        case "$op" in
          decaps) bound=34 ;;
          keygen) bound=197 ;;
          encaps) bound=532 ;;
        esac
        echo "$arch $op unwind $bound"
        if ! "$cb" "$@" model.c --function "${op}_case" --unwind "$bound" \
          --unwinding-assertions --bounds-check --pointer-check --pointer-overflow-check \
          --signed-overflow-check --div-by-zero-check --undefined-shift-check \
          --drop-unused-functions --slice-formula > "$work/log" 2>&1 ||
          ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log" ||
          ! grep -q '^\*\* 0 of [1-9][0-9]* failed' "$work/log"; then
            cat "$work/log" >&2
            exit 1
        fi
        grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
    done
done
