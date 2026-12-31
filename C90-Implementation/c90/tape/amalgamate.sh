#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
sh checked/amalgamate.sh
for part in tape/tape.h tape/tape.c
do
    printf '\n/* %s */\n' "$part"
    sed '/^#include "/d' "$part"
done
