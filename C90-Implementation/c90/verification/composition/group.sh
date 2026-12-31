#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work/action-graph.c" "$work/log"; rmdir "$work"' EXIT
fc=${FRAMAC:-frama-c}
"$fc" -version
echo
sed '/^static int collect(/i\#include "children.h"
     /^    unsigned i, mid;$/a\#define collect(c,f,p,ix,n,s,b) tree_summary(c,f,p,ix,n,s,b,count)
     /^int ch_valid(/i\#undef collect\n#define collect(c,f,p,ix,n,s,b) tree_summary(c,f,p,ix,n,s,b,COUNT+1)' ../../action.c > "$work/action-graph.c"
sed '/^#include "children.h"/d; /^#define collect(/d; /^#undef collect/d' "$work/action-graph.c" | cmp - ../../action.c

for model in ${MODELS:-native small i386}; do
    case "$model" in
        native) mach=x86_64; mode=-UCH_SMALL ;;
        small) mach=x86_64; mode=-DCH_SMALL ;;
        i386) mach=x86_32; mode=-UCH_SMALL ;;
        *) exit 2 ;;
    esac
    for n in ${COUNTS:-75 104 131}; do
        for name in ${CASES:-ladder images candidate subtree validation schedule}; do
            case "$name" in
              ladder) set -- -eva-slevel-function multiple:8 -eva-split-return-function multiple:full ;;
              images) set -- -eva-slevel-function quotient:8 ;;
              candidate) set -- -eva-use-spec multiple,quotient ;;
              subtree) set -- -eva-split-limit 160 -eva-split-return-function step_summary:full ;;
              validation) set -- -eva-slevel-function ch_valid:800 -eva-split-return-function step_summary:full ;;
              schedule) set -- -eva-slevel-function ch_act:16000 -eva-use-spec multiple,slot ;;
              *) exit 2 ;;
            esac
            case "$name" in ladder|images|candidate) [ "$n" = 131 ] || continue ;; esac
            echo "$model $n $name"
            "$fc" -machdep "$mach" -eva -eva-slevel 180 -eva-slevel-merge-after-loop @all \
             -eva-no-print -main "$name" "$@" \
             -cpp-extra-args="-I$work -I. -I../.. -DCOUNT=$n $mode" group.c > "$work/log" 2>&1 || {
                 cat "$work/log" >&2
                 exit 1
             }
            if ! grep -q '^  0 alarms generated' "$work/log" ||
               ! grep -q '^  100% of the logical properties reached have been proven' "$work/log" ||
               ! grep -q "done for function $name" "$work/log" ||
               grep -qE 'eva:alarm|non-terminating|status unknown|status invalid' "$work/log"; then
                 cat "$work/log" >&2
                 exit 1
            fi
            grep -E 'functions analyzed|statements reached|alarms generated|Assertions|Preconditions' "$work/log"
        done
    done
done
echo "All selected action analyses completed without alarms."
