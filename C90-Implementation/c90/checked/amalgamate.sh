#!/bin/sh
# The bounded one-file core followed by the full checked API.
set -eu
cd "$(dirname "$0")/.."
sh amalgamate.sh
for part in checked/checked.h checked/checked.c
do
    printf '\n/* %s */\n' "$part"
    sed '/^#include "/d' "$part"
done
