#!/bin/sh
# Reproduce the selected checks from a fresh repository checkout.
set -eu
cd "$(dirname "$0")"
case "${1:-fast}" in
    fast)
        make -C c90 check fixtures tiny-field
        python3 -IBS c90/tests/check_field.py
        python3 -IBS c90/tests/check_codec.py
        python3 -IBS ../research-isogenies/round18/check_primes.py
        ;;
    vectors)
        make -C c90 full
        make -C c90 affine actions
        (cd ../research-isogenies/round18 && python3 -BS -m unittest -v test_chord test_chord_agreement)
        python3 -IBS c90/verification/visits/replay.py
        ;;
    lean)
        for group in assurance/standalone assurance/fields assurance/codec assurance/sampling \
                     c90/verification/lanes c90/verification/arithmetic \
                     c90/verification/control c90/verification/exchange
        do
            echo "Checking $group"
            sh "$group/check.sh"
        done
        ;;
    mathlib)
        sh assurance/formal/check.sh
        ;;
    helpers)
        (cd assurance/formal && python3 -IBS ../helper_audit.py std)
        (cd assurance/formal && lake env python3 -IBS ../helper_audit.py mathlib)
        python3 -IB audit.py
        ;;
    tools)
        make -C c90 sanitize
        sh c90/verification/ct/run.sh
        sh c90/verification/binary/check-branches.sh
        sh c90/verification/eva/run.sh
        sh c90/verification/bmc/run.sh
        ;;
    all)
        for phase in fast vectors lean mathlib helpers tools
        do
            sh ./replay.sh "$phase"
        done
        ;;
    *)
        echo "Usage: sh replay.sh [fast|vectors|lean|mathlib|helpers|tools|all]" >&2
        exit 2
        ;;
esac
echo "Replay completed for ${1:-fast}"
