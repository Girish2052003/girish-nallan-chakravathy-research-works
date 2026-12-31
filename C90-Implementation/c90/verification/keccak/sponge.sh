#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/sponge.inc" "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
sha256sum ../../shake.c ../../shake.h sponge.c sponge.sh
sed '/^void ch_shake(/i\static void observe(lane *state);\n#define permute observe' ../../shake.c > "$work/sponge.inc"
sed '/^static void observe(lane \*state);$/d; /^#define permute observe$/d' "$work/sponge.inc" | cmp - ../../shake.c

for arch in LP64 ILP32; do
    case "$arch" in
      LP64) set -- --arch x86_64 --LP64 ;;
      ILP32)
        set -- --arch i386 --ILP32
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
        fi ;;
    esac
    while read -r domain profile input output; do
        echo "$arch $domain $profile $input $output"
        if ! "$cb" "$@" -I"$work" -I../.. -DIN_BYTES="$input" -DOUT_BYTES="$output" \
           sponge.c --unwind 416 --unwinding-assertions --bounds-check \
           --pointer-check --pointer-overflow-check --signed-overflow-check \
           --div-by-zero-check --undefined-shift-check --drop-unused-functions \
           --slice-formula > "$work/log" 2>&1 ||
           ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log"; then
            cat "$work/log" >&2
            exit 1
        fi
        grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
    done <<'CASES'
param 128 83 65
param 192 116 98
param 256 147 129
G 128 220 93
G 192 316 136
G 256 412 178
H 128 220 32
H 192 316 32
H 256 412 32
edge folded-width 115 97
edge empty 0 32
edge short 135 135
edge exact 136 136
edge long 137 137
edge none 136 0
CASES
done
