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
    packages)
        CC=${GCC:-gcc} sh c90/tests/packages.sh
        CC=${CLANG:-clang-19} sh c90/tests/packages.sh
        ;;
    vectors)
        make -C c90 full
        sh c90/checked/run.sh full
        make -C c90 affine actions
        (cd ../research-isogenies/round18 && python3 -BS -m unittest -v test_chord test_chord_agreement)
        python3 -IBS c90/verification/visits/replay.py
        ;;
    lean)
        for group in assurance/standalone assurance/fields assurance/codec assurance/sampling \
                     c90/verification/lanes c90/verification/arithmetic \
                     c90/verification/control c90/verification/exchange c90/verification/keccak
        do
            echo "Checking $group"
            sh "$group/check.sh"
        done
        sh c90/verification/limbs/check-lean.sh
        sh c90/verification/framing/check-lean.sh
        sh c90/verification/decision/check-lean.sh
        sh c90/verification/radix/check-lean.sh
        ;;
    mathlib)
        sh assurance/formal/check.sh
        sh assurance/distributions/check.sh
        sh assurance/spread-certificate/check.sh
        sh c90/verification/zmod/check-lean.sh
        sh c90/verification/validation/check.sh
        sh c90/verification/geometry/check.sh
        sh c90/verification/abscissa/check.sh
        ;;
    helpers)
        (cd assurance/formal && python3 -IBS ../helper_audit.py std)
        (cd assurance/formal && lake env python3 -IBS ../helper_audit.py mathlib)
        python3 -IB audit.py
        ;;
    tools)
        make -C c90 sanitize
        sh c90/checked/run.sh light
        sh c90/verification/ct/run.sh
        sh c90/verification/binary/check-branches.sh
        sh c90/verification/eva/run.sh
        sh c90/verification/bmc/run.sh
        ;;
    easycrypt)
        sh assurance/easycrypt/check.sh
        ;;
    objects)
        sh c90/verification/trace/check.sh
        sh c90/verification/checked-trace/check.sh
        sh c90/verification/ranges/check.sh
        sh c90/verification/stack-use/check.sh
        sh c90/verification/reads/check.sh
        ;;
    extended|memcheck)
        sh assurance/replay-executions.sh "$1"
        ;;
    calls|composition|radix|arithmetic)
        sh assurance/replay-sources.sh "$1"
        ;;
    inventory)
        sha256sum --quiet -c SHA256SUMS
        output=$(mktemp)
        trap 'rm -f "$output"' EXIT
        python3 -IB audit.py > "$output"
        cat "$output"
        diff -u evidence/inventory.txt "$output"
        ;;
    all)
        for phase in inventory fast packages vectors extended memcheck lean mathlib helpers easycrypt objects tools calls composition radix arithmetic
        do
            sh ./replay.sh "$phase"
        done
        ;;
    *)
        echo "Usage: sh replay.sh [fast|packages|vectors|extended|memcheck|lean|mathlib|helpers|tools|easycrypt|objects|calls|composition|radix|arithmetic|inventory|all]" >&2
        exit 2
        ;;
esac
echo "Replay completed for ${1:-fast}"
