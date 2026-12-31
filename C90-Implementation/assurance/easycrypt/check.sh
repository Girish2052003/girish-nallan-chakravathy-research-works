#!/bin/sh
set -eu
cd "$(dirname "$0")"
ec=${EASYCRYPT:-easycrypt}
work=$(mktemp -d)
trap 'rm -f "$work/report" "$work/config" "$work/Negative.ec"; rmdir "$work"' EXIT
"$ec" config > "$work/config" 2>&1
grep -q 'Z3@4.12.6' "$work/config" || {
    echo 'Configure Z3 4.12.6 in Why3 for this replay.' >&2
    exit 1
}
echo "EasyCrypt proof replay with Z3 4.12.6"
sha256sum Chord.ec TwoStage.ec Failure.ec
for proof in Chord.ec TwoStage.ec Failure.ec; do
    if grep -Eiw 'admit|axiom|abort|pragma|sorry|admitted' "$proof"; then exit 1; fi
    if ! "$ec" compile -no-eco -script -p Z3 -timeout 30 "$proof" > "$work/report" 2>&1 ||
       ! grep -Eq '^P [0-9]+ [0-9]+ 1\.00000 ' "$work/report" ||
       grep -Eq '\[critical\]|\[error\]|\[warning\]' "$work/report"; then
        cat "$work/report" >&2
        exit 1
    fi
    awk '/^lemma / {print "verified", $2; n++} END {if(!n) exit 1}' "$proof"
done
# A build configured to skip proofs must fail the replay.
printf '%s\n' 'require import AllCore.' 'lemma negative_control : false.' 'proof. by trivial. qed.' > "$work/Negative.ec"
if "$ec" compile -no-eco -script -p Z3 -timeout 30 "$work/Negative.ec" > "$work/report" 2>&1 ||
   ! grep -Eqi 'cannot close|cannot prove|proof.*incomplete|still open' "$work/report"; then
    cat "$work/report" >&2
    exit 1
fi
echo "False lemma rejected in separate negative control."
echo "Proof replay completed."
