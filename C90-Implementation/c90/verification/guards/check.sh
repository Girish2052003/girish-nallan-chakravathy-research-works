#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -f "$out/guards.inc" "$out/log" "$out/results" "$out/Properties.txt" "$out/CBMC.txt" && rmdir "$out"' EXIT
./run.sh "$out" >"$out/CBMC.txt"
diff -u CBMC.txt "$out/CBMC.txt"
diff -u Properties.txt "$out/Properties.txt"
printf '%s\n' 'Replayed all 63 guard, size-query and clear checks.'
