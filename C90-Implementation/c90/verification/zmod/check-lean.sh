#!/bin/sh
set -eu
cd "$(dirname "$0")"
here=$PWD
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
trap 'exit 1' INT TERM HUP

sh ../limbs/check-lean.sh "$out" >"$out/limbs.log" 2>&1 || {
    cat "$out/limbs.log"
    exit 1
}
tail -n 1 "$out/limbs.log"

cd ../../../assurance/formal
lake env sh -ec '
  out=$1
  here=$2
  export LEAN_PATH="$out:$LEAN_PATH"
  lean --version
  set -- "$here/MontBridge.lean" "$here/FoldBridge.lean" "$here/Translation.lean" \
      "$here/ApplyPad.lean" "$here/Concrete.lean" "$here/Scan.lean"
  : >"$out/log"
  for path in Chord.lean "$@"; do
    stem=$(basename "$path" .lean)
    echo "Checking $stem.lean"
    lean -j2 -DwarningAsError=true --root="$(dirname "$path")" \
        -o "$out/$stem.olean" "$path" >"$out/module.log" 2>&1 || {
        cat "$out/module.log"
        exit 1
    }
    cat "$out/module.log"
    cat "$out/module.log" >>"$out/log"
  done
  python3 -IBS "$here/axioms.py" "$out/log" "$@"
' sh "$out" "$here"
