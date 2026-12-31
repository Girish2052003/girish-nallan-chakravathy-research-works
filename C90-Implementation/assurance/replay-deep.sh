#!/bin/sh
set -eu
cd "$(dirname "$0")/../c90"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP

check_log() {
    report=$1
    shift
    echo "Replaying $report"
    if ! sh "$@" > "$work/log"; then
        tail -n 25 "$work/log" >&2
        exit 1
    fi
    diff -u "$report" "$work/log"
}

case "$1" in
    tape)
        check_log tape/CBMC.txt tape/verify.sh
        check_log tape/LIGHT.txt tape/run.sh light
        # A fresh run compares all four complete transcripts, including
        # profile 256 on i386. The stored records cover the indicated spans.
        sh tape/run.sh full > "$work/full"
        head -n 14 "$work/full" | diff -u tape/FULL.txt -
        sed -n '2,7p' "$work/full" | diff -u tape/I386.txt -
        grep -qx 'All four full runs agreed.' "$work/full"
        ;;
    validation-init)
        python3 -IBS verification/validation-init/replay.py
        ;;
    shake-init|codec-init)
        sh "verification/$1/check.sh"
        ;;
    provider)
        python3 -IBS verification/provider/run.py
        ;;
    tape-split)
        check_log tape/I386-256.txt tape/replay-split.sh
        ;;
    tape-init)
        python3 -IBS verification/tape-init/verify.py
        ;;
    big-endian)
        check_log verification/big-endian/RESULTS.txt verification/big-endian/check.sh
        check_log verification/big-endian/CBMC.txt verification/big-endian/verify.sh
        ;;
    source-flow)
        check_log verification/source-flow/CHECKS.txt verification/source-flow/check.sh
        ;;
    byte-loops)
        check_log verification/byte-loops/RESULTS.txt verification/byte-loops/verify.sh
        ;;
    sampler-wp)
        sh verification/sampler-wp/check-all.sh
        ;;
    action-links)
        check_log verification/action-links/CHECKS.txt verification/action-links/check.sh
        ;;
    deductive)
        python3 -IB verification/deductive/compare.py
        python3 -IBS verification/deductive/handoff.py
        python3 -IBS verification/deductive/copy_check.py
        python3 -IBS verification/deductive/projection.py
        python3 -IBS verification/deductive/context.py
        python3 -IBS verification/deductive/transitions.py
        python3 -IBS verification/deductive/prove.py
        ;;
    *)
        exit 2
        ;;
esac
