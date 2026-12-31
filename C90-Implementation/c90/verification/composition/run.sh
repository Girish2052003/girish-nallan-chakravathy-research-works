#!/bin/sh
# Check the actual entry points with local, documented call summaries.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -f "$work"/chord-split.c "$work"/log; rmdir "$work"' EXIT
fc=${FRAMAC:-frama-c}
"$fc" -version
echo
sed '/^    return CH_INTERNAL \*/i\    /*@ split complete; */\n    /*@ split found; */
     /^    return CH_RETRY\*/i\    /*@ split found; */\n    /*@ split ok; */
     /^    return CH_INVALID \*/i\    /*@ split invalid; */\n    /*@ split ok; */\n    /*@ split match; */' ../../chord.c > "$work/chord-split.c"

sed '/^    \/\*@ split /d' "$work/chord-split.c" | cmp - ../../chord.c
for profile in ${PROFILES:-128 192 256}; do
    for model in ${MODELS:-native small i386}; do
        case "$model" in
            native) mach=x86_64; mode=-UCH_SMALL ;;
            small) mach=x86_64; mode=-DCH_SMALL ;;
            i386) mach=x86_32; mode=-UCH_SMALL ;;
            *) exit 2 ;;
        esac
        for name in ${CASES:-dimensions generation receiving sending}; do
            echo "$profile $model $name"
            "$fc" -machdep "$mach" -eva -eva-slevel 1800 \
             -eva-slevel-function ch_init:20000 -eva-slevel-merge-after-loop @all \
             -eva-split-return-function draw_message:full -eva-use-spec append,pop -eva-no-print -main "$name" \
             -cpp-extra-args="-I$work -I../.. -DPROFILE=$profile $mode" api.c > "$work/log" 2>&1 || {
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
            grep -E 'functions analyzed|statements reached|alarms generated|Assertions|Preconditions|show_each_' "$work/log" | sed 's/.*Frama_C_show_each_/  /'
        done
    done
done
echo "All selected API analyses completed without alarms."
