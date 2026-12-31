#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "$#" -gt 1 ] || { [ "$#" = 1 ] && [ "$1" != --inventory ]; }; then
    echo "Run sh check-all.sh [--inventory]" >&2
    exit 2
fi
for suite in run receiver routing keygen; do
    python3 -IBS "$suite.py" "$@"
done
