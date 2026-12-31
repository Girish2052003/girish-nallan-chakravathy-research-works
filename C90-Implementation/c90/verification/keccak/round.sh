#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/round.inc" "$work/log"; rmdir "$work"' EXIT
cb=${CBMC:-cbmc}
"$cb" --version
z3 --version
sha256sum ../../shake.c ../../shake.h round.c round.sh
sed -n '1,/^static unsigned long \*half_at/{ /^static unsigned long \*half_at/d; p; }' ../../shake.c |
    sed 's/^static void permute(lane a\[25\])$/static void one_round(lane a[25], unsigned round_id)/; s/^    for (r = 0; r < 24; ++r) {$/    r = round_id; {/' > "$work/round.inc"

test "$(grep -c '^    r = round_id; {$' "$work/round.inc")" = 1
test "$(grep -c '^static void one_round' "$work/round.inc")" = 1
{
    sed 's/^static void one_round(lane a\[25\], unsigned round_id)$/static void permute(lane a[25])/; s/^    r = round_id; {$/    for (r = 0; r < 24; ++r) {/' "$work/round.inc"
    sed -n '/^static unsigned long \*half_at/,$p' ../../shake.c
} | cmp - ../../shake.c
for engine in SAT Z3; do
    for arch in LP64 ILP32; do
        case "$arch" in
          LP64) set -- --arch x86_64 --LP64 ;;
          ILP32)
            set -- --arch i386 --ILP32
            if [ -n "${I386_HEADERS:-}" ]; then
                set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
            fi ;;
        esac
        if [ "$engine" = Z3 ]; then set -- "$@" --z3; fi
        echo "$engine $arch"
        if ! "$cb" "$@" -I"$work" -I../.. round.c --unwind 416 \
            --unwinding-assertions --bounds-check --pointer-check --pointer-overflow-check \
            --signed-overflow-check --div-by-zero-check --undefined-shift-check \
            --drop-unused-functions --slice-formula > "$work/log" 2>&1 ||
            ! grep -qx 'VERIFICATION SUCCESSFUL' "$work/log"; then
            cat "$work/log" >&2
            exit 1
        fi
        grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$work/log"
    done
done
