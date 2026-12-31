#!/bin/sh
set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d)
trap 'rm -f "$dir/check"; rmdir "$dir"' EXIT
${CC:-cc} --version | head -1
valgrind --version
for conf in -UCH_SMALL -DCH_SMALL
do
    echo "$conf"
    ${CC:-cc} -std=c90 -pedantic-errors -O3 -Wall -Wextra -Werror -g ${CPPFLAGS:-} \
      -DCH_TEST_TINY "$conf" ../../chord.c ../../action.c ../../point.c ../../field.c \
      ../../shake.c trace.c ${LDFLAGS:-} -o "$dir/check"
    valgrind ${VGOPTION:-} --tool=memcheck --quiet --error-exitcode=89 "$dir/check"
done
