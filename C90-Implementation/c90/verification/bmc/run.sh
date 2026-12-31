#!/bin/sh
# Run from any working directory. Writes only the named output directory.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=${C90:-"$here/../.."}
solver=${CBMC:-cbmc}
report=${1:-"$here/replay"}
mkdir -p "$report"
report=$(CDPATH= cd -- "$report" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP

for f in action.c field.c point.c shake.c chord.c chord.h internal.h shake.h; do
    cp "$source_dir/$f" "$work/"
done
cp "$here/cases.c" "$here/run.sh" "$here/targets.txt" "$work/"
cd "$work"
sha256sum action.c field.c point.c shake.c chord.c chord.h internal.h shake.h \
    cases.c run.sh targets.txt > "$report/sources.sha256"
"$solver" --version > "$report/summary.txt"
echo 'model case unwind result' >> "$report/summary.txt"

for model in LP64 ILP32; do
    case "$model" in
      LP64) set -- --arch x86_64 --LP64 ;;
      ILP32)
        set -- --arch i386 --ILP32 -DCH_SMALL
        if [ -n "${I386_HEADERS:-}" ]; then
            set -- "$@" -I"$I386_HEADERS" -I/usr/include/x86_64-linux-gnu
        fi
        ;;
    esac
    while read -r name unwind supported; do
        [ -n "$name" ] || continue
        case "$supported" in
            both|"$model") ;;
            LP64|ILP32) continue ;;
            *) echo "Unexpected architecture selector $supported" >&2; exit 1 ;;
        esac
        echo "Checking $model $name"
        log="$report/$model-$name.txt"
        if (
            ulimit -v "${MEMORY_KB:-1900000}"
            timeout "${SECONDS_PER_CASE:-300}" "$solver" "$@" -I. cases.c \
                --function "${name}_case" --unwind "$unwind" --unwinding-assertions \
                --bounds-check --pointer-check --pointer-overflow-check \
                --signed-overflow-check --div-by-zero-check --undefined-shift-check \
                --drop-unused-functions --slice-formula < /dev/null
        ) > "$log" 2>&1 && grep -qx 'VERIFICATION SUCCESSFUL' "$log"; then
            echo "$model $name $unwind PASS" >> "$report/summary.txt"
        else
            echo "$model $name $unwind INCOMPLETE" >> "$report/summary.txt"
            tail -n 25 "$log" >&2
            exit 1
        fi
    done < targets.txt
done
cat "$report/summary.txt"
