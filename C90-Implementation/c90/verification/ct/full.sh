#!/bin/sh
set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d)
trap 'rm -f "$dir/check"; rmdir "$dir"' EXIT
${CC:-cc} --version | head -1
valgrind --version
set -- "${1:-128}"
case "$1" in
    0) flags=-DCH_TEST_TINY ;;
    128|192|256) flags=-UCH_TEST_TINY ;;
    *) exit 2 ;;
esac
${CC:-cc} -std=c90 -pedantic-errors -O3 -Wall -Wextra -Werror -g ${CPPFLAGS:-} \
    "$flags" ../../chord.c ../../action.c ../../point.c ../../field.c ../../shake.c \
    ../../checked/checked.c full.c ${LDFLAGS:-} -o "$dir/check"
valgrind ${VGOPTION:-} --tool=memcheck --quiet --error-exitcode=89 \
    --exit-on-first-error=yes "$dir/check" "$1"
echo "Memcheck completed without a reported error"
