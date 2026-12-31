#!/bin/sh
# Run in the isolated replay directory after extracting power.inc.
set -eu
echo "import Profile"
echo "namespace Chord.C90.Limbs"
echo "open Chord.Certificates"
echo "set_option maxRecDepth 8192"
echo "set_option maxHeartbeats 6000000"
for mode in -UCH_SMALL -DCH_SMALL; do
    "${CC:-cc}" -std=c90 -pedantic-errors -Wall -Wextra -Werror -O3 \
        -DCH_TEST_TINY "$mode" schedule.c -o export-schedules
    ./export-schedules
done
echo "end Chord.C90.Limbs"
