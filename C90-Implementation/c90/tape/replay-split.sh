#!/bin/sh
# Replay three independent public-fixture tests on the i386 ABI.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
runner=${I386_RUNNER-qemu-i386}
"${CC32:-cc}" -std=c90 -pedantic-errors -Wall -Wextra -Werror -DCH_TEST_TINY \
  -O3 -static -m32 ../single/chord_tape.c split.c -o "$work/split"
run_one() {
    if [ -n "$runner" ]; then
        "$runner" "$work/split" "$1"
    else
        "$work/split" "$1"
    fi
}
run_one decaps > "$work/decaps" &
recv=$!
run_one encaps > "$work/encaps" &
send=$!
run_one keygen > "$work/keygen" &
generate=$!
rc=0
for job in "$generate" "$send" "$recv"; do
    wait "$job" || rc=1
done
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
cat "$work/keygen" "$work/encaps" "$work/decaps"
