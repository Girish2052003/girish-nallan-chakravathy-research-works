#!/bin/sh
set -eu
LC_ALL=C; export LC_ALL
cd "$(dirname "$0")"
ec=${EASYCRYPT:-easycrypt}
work=$(mktemp -d)
trap 'rm -f "$work"/*.ec "$work"/report "$work"/config; rmdir "$work"' EXIT
"$ec" config > "$work/config" 2>&1
grep -q 'Z3@4.12.6' "$work/config" || {
    echo 'Configure Z3 4.12.6 in Why3 for this replay.' >&2
    exit 1
}
echo 'EasyCrypt lazy oracle, conditioning and fixed pools with Z3 4.12.6'
# Replay the imported local proof chain as direct compile targets too.
for file in ../easycrypt/Chord.ec ../easycrypt/TwoStage.ec ../easycrypt/Failure.ec *.ec; do
    cp "$file" "$work/"
    sha256sum "$file"
done
for file in "$work"/*.ec; do
    if grep -Eiw 'admit|axiom|abort|pragma|sorry|admitted' "$file"; then exit 1; fi
    if ! "$ec" compile -no-eco -script -I "$work" -p Z3 -timeout 45 "$file" > "$work/report" 2>&1 ||
       ! grep -Eq '^P [0-9]+ [0-9]+ 1\.00000 ' "$work/report" ||
       grep -Eiq '^\[?(error|warning|critical)|^E |^\[.*\] \[(critical|error|warning)\]' "$work/report"; then
        tail -n 40 "$work/report" >&2
        exit 1
    fi
    name=$(basename "$file")
    case "$name" in
      Chord.ec|TwoStage.ec|Failure.ec) echo "replayed dependency $name" ;;
      *) awk -v file="$name" '/^lemma / {print "verified", file, $2; n++} END {if(!n) exit 1}' "$file" ;;
    esac
done
# Corrupt the candidate cache update. The first-lookup property must fail.
sed 's/if t\.\[m\] = None then t\.\[m <- v\] else t/if t.[m] = None then t else t.[m <- v]/' LazyKey.ec > "$work/Negative.ec"
if cmp -s LazyKey.ec "$work/Negative.ec" ||
   "$ec" compile -no-eco -script -I "$work" -p Z3 -timeout 45 "$work/Negative.ec" > "$work/report" 2>&1 ||
   ! grep -Eqi 'cannot close|cannot prove|nothing to rewrite|proof.*incomplete|still open' "$work/report"; then
    tail -n 40 "$work/report" >&2
    exit 1
fi
echo 'Inverted cache insertion rejected in separate negative control.'
# Changing the generated completion OR to AND loses a valid first draw.
sed 's#(found \\/ ok)#(found /\\ ok)#' Source.ec > "$work/BadGate.ec"
sed 's/MessageLaw Source\./MessageLaw BadGate./' Bridge.ec > "$work/BadAgreement.ec"
if cmp -s Source.ec "$work/BadGate.ec" || cmp -s Bridge.ec "$work/BadAgreement.ec" ||
   "$ec" compile -no-eco -script -I "$work" -p Z3 -timeout 45 "$work/BadAgreement.ec" > "$work/report" 2>&1 ||
   ! grep -Eqi 'cannot close|cannot prove|proof.*incomplete|still open' "$work/report"; then
    tail -n 40 "$work/report" >&2
    exit 1
fi
echo 'Changed key completion gate rejected in separate negative control.'
echo 'Proof replay completed.'
