#!/bin/sh
# Rerun long, deterministic C tests and check the complete output.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -f "$work/out" "$work/log"; rmdir "$work"' EXIT
trap 'exit 1' INT TERM HUP

case "${1:-}" in
    extended)
        for mode in small asan i386; do
            echo "Running the $mode exchange driver"
            sh c90/tests/extended.sh "$mode" > "$work/log"
            cat "$work/log"
            tail -n +4 "$work/log" > "$work/out"
            diff -u evidence/full-size.txt "$work/out"
            diff -u "evidence/$mode-full.txt" "$work/log"
        done
        echo "Running the checked single-file driver"
        CC=${CLANG:-clang-19} sh c90/tests/extended.sh checked > "$work/log"
        cat "$work/log"
        diff -u c90/checked/FULL.txt "$work/log"
        diff -u evidence/clang-checked.txt "$work/log"
        ;;
    memcheck)
        for profile in 0 128 192 256; do
            echo "Running Memcheck for profile $profile"
            sh c90/verification/ct/full.sh "$profile" > "$work/log"
            cat "$work/log"
            diff -u "evidence/memcheck-checked-$profile.txt" "$work/log"
        done
        ;;
    *) echo 'Use extended or memcheck' >&2; exit 2 ;;
esac
