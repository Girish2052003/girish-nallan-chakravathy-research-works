#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/step.inc" "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
sha256sum prefix.c prefix.sh ../../action.c ../../internal.h ../../chord.h
sed -n '/^        count = 0;$/,+2p' ../../action.c | tail -n 1 > "$work/step.inc"
test "$(cat "$work/step.inc")" = '            if (!seen[i]) indices[count++] = i;'
for arch in LP64 ILP32; do
    case "$arch" in
      LP64) set -- --arch x86_64 --LP64 ;;
      ILP32)
        set -- --arch i386 --ILP32
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
        fi ;;
    esac
    echo "$arch"
    if ! "$cb" "$@" -I"$work" prefix.c --unwind 1 --unwinding-assertions \
        --bounds-check --pointer-check --pointer-overflow-check \
        --signed-overflow-check --unsigned-overflow-check --undefined-shift-check \
        --drop-unused-functions --slice-formula > "$work/log" 2>&1 ||
        ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log"; then
        cat "$work/log" >&2
        exit 1
    fi
    grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
done
