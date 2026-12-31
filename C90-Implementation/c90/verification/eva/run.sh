#!/bin/sh
# Default run uses the installed Frama-C Eva plugin. FRAMAC can name
# an equivalent launcher for an unpacked installation.
set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d)
trap 'rm -f "$dir/log"; rmdir "$dir"' EXIT
fc=${FRAMAC:-frama-c}
"$fc" -version
echo
rc=0
for profile in 128 192 256
do
    for mode in -UCH_SMALL -DCH_SMALL
    do
        for name in ${CASES:-integers field product order wire byte_ops group squeeze transcript parameter read_digit encode}
        do
            echo "$profile $mode $name"
            case "$name" in
                read_digit|encode)
                    set -- -eva-slevel 700 -eva-slevel-function pop:15,append:8 -eva-domains cvalue,octagon ;;
                *) set -- -eva-slevel 1800 -eva-slevel-function permute:4000 ;;
            esac
            "$fc" -eva -eva-no-print "$@" \
               -eva-slevel-merge-after-loop @all -main "$name" \
               -cpp-extra-args="-DPROFILE=$profile $mode" entry.c > "$dir/log" 2>&1 || {
                 cat "$dir/log"
                 exit 1
               }
            grep -E 'functions analyzed|alarms? generated|Preconditions|Assertions' "$dir/log"
            if ! grep -q '^  0 alarms generated' "$dir/log" ||
               ! grep -q '^  100% of the logical properties reached have been proven' "$dir/log" ||
               ! grep -q "done for function $name" "$dir/log"; then
                cat "$dir/log" >&2
                rc=1
            fi
        done
    done
done
exit "$rc"
