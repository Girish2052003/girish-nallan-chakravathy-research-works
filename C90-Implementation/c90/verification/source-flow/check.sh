#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
python3 -IB extract.py --emit "$work"
export LEAN_PATH="$work"
lean --version
lean -j1 -DwarningAsError=true -o "$work/Flow.olean" Flow.lean
lean -j1 -DwarningAsError=true --root="$work" "$work/Certificate.lean"
if lean -j1 -DwarningAsError=true --root="$work" "$work/Negative.lean" >"$work/invalid" 2>&1; then
    echo "Unexpected acceptance of a private input to an observation." >&2
    exit 1
fi
grep -q 'decide.*proved that the proposition' "$work/invalid" &&
grep -qx 'is false' "$work/invalid" || { cat "$work/invalid" >&2; exit 1; }
echo "The extractor classified the synthetic branch as private. Lean rejected the invalid edge."
