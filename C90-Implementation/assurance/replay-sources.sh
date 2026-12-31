#!/bin/sh
# Recompute the source checks in fresh work directories.
set -eu
cd "$(dirname "$0")/../c90/verification"
v=$PWD
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
trap 'exit 1' INT TERM HUP

check_log() {
    report=$1
    shift
    echo "Replaying $report"
    if ! sh "$@" > "$out/replay.txt"; then
        tail -n 25 "$out/replay.txt" >&2
        exit 1
    fi
    diff -u "$report" "$out/replay.txt"
}

case "${1:-}" in
    calls)
        ( if [ -n "${ARITH_Z3_DIR:-}" ]; then export PATH="$ARITH_Z3_DIR:$PATH"; fi
          check_log action-links/CBMC.txt action-links/check-c.sh )
        check_log ../checked/CBMC.txt ../checked/verify.sh
        sh guards/check.sh
        check_log dispatch/CHECKS.txt dispatch/check.sh
        check_log decision/CBMC.txt decision/check.sh
        check_log framing/CBMC.txt framing/check.sh
        check_log keccak/ROUND.txt keccak/round.sh
        check_log keccak/SPONGE.txt keccak/sponge.sh
        ;;
    composition)
        check_log composition/API.txt composition/run.sh
        check_log composition/GROUP.txt composition/group.sh
        check_log composition/PREFIX.txt composition/prefix.sh
        ;;
    radix)
        if [ -n "${ARITH_Z3_DIR:-}" ]; then
            export PATH="$ARITH_Z3_DIR:$PATH"
        fi
        cd "$v/radix"
        python3 -IBS check-c.py "$out"
        python3 -IBS check-row.py "$out"
        python3 -IBS check-eva.py "$out"
        sha256sum --quiet -c "$out/sources.sha256" "$out/rows.sha256" "$out/i386.sha256"
        diff -ur results "$out"
        ;;
    arithmetic)
        if [ -n "${ARITH_Z3_DIR:-}" ]; then
            export PATH="$ARITH_Z3_DIR:$PATH"
        fi
        cd "$v/limbs"
        python3 -IBS check-c.py "$out/words"
        python3 -IBS check-init.py "$out/words"
        python3 -IBS records.py "$out/words" "$out/split"
        diff -ur results "$out/split"
        cd "$v/zmod"
        python3 -IBS check-c.py "$out/field"
        sha256sum --quiet -c "$out/field/sources.sha256"
        diff -ur results "$out/field"
        ;;
    *) echo "Use calls, composition, radix or arithmetic" >&2; exit 2 ;;
esac
