#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$1
export LC_ALL=C
cb=${CBMC:-cbmc}
"$cb" --version
sha256sum -c Reviewed.sha256
python3 -IBS extract.py >"$out/guards.inc"
(cd "$out" && sha256sum guards.inc)
: >"$out/results"
# All invocations are serial. Include named profiles, the production
# rejection of zero and the alternative test-only profile zero.
verify()
{
    operation=$1
    shift
    echo "$abi $profile_mode $operation $width"
    case "$abi" in
      LP64) set -- -DABI_BITS=64 -DWORD_BITS=32 "$@" ;;
      LP64-small) set -- -DABI_BITS=64 -DWORD_BITS=16 -DCH_SMALL "$@" ;;
      ILP32)
        set -- -DABI_BITS=32 -DWORD_BITS=16 "$@"
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu "$@"
        fi ;;
    esac
    "${CC:-cc}" "$bits" -std=c90 -pedantic-errors -Wall -Wextra -Werror \
        -I"$out" "$@" -fsyntax-only guard.c
    if ! "$cb" --c89 --arch "$arch" "$model" -I"$out" "$@" guard.c \
       --function "${operation}_case" --unwind 501 --unwinding-assertions \
       --bounds-check --pointer-check --pointer-overflow-check \
       --signed-overflow-check --unsigned-overflow-check --div-by-zero-check \
       --undefined-shift-check --drop-unused-functions --slice-formula \
       >"$out/log" 2>&1 || ! grep -qx 'VERIFICATION SUCCESSFUL' "$out/log" ||
       ! grep -q "^\[${operation}_case\.assertion\." "$out/log"
    then
        cat "$out/log" >&2
        exit 1
    fi
    grep -E '^\*\* 0 of |^VERIFICATION SUCCESSFUL' "$out/log"
    grep '^\[' "$out/log" >>"$out/results"
}

for abi in LP64 LP64-small ILP32
do
    case "$abi" in
      LP64*) bits=-m64; arch=x86_64; model=--LP64 ;;
      ILP32) bits=-m32; arch=i386; model=--ILP32 ;;
    esac
    width=all
    for profile_mode in production tiny-enabled
    do
        set --
        if [ "$profile_mode" = tiny-enabled ]; then set -- -DCH_TEST_TINY; fi
        for op in sizes generate send receive
        do
            verify "$op" "$@"
        done
    done
    profile_mode=clear-bytes
    for width in 1 2 4 32 38 52 65 66 97 129 250 374 498
    do
        verify clear "-DCLEAR_WIDTH=$width"
    done
done
sort -u "$out/results" >"$out/Properties.txt"
(cd "$out" && sha256sum Properties.txt)
