"""Instrument the shipping loops with contracts for one arbitrary byte."""
from pathlib import Path
import re
import sys

C = Path(__file__).resolve().parents[2]
UNITS = {
    "ch_clear": ("field.c","void ch_clear("),
    "wipe": ("shake.c","static void wipe("),
    "finish": ("checked/checked.c","static int finish("),
    "pick": ("chord.c","static void pick("),
    "keep": ("chord.c","static void keep(")
}

PRE = """#include <assert.h>
#include <stddef.h>
#define CH_OK 0
extern size_t nondet_size(void);
extern unsigned char nondet_byte(void);
extern unsigned nondet_unsigned(void);
extern int nondet_int(void);

#define EXTENT 66049UL
static size_t observed, length, start;
static unsigned char pool[EXTENT], source[EXTENT];
static unsigned char before, after;
"""


def render(name):
    unit, signature = UNITS[name]
    src = (C/unit).read_text(encoding="ascii")
    if src.count(signature) != 1:
        raise ValueError(signature)
    begin = src.index(signature)
    body = src[begin:src.index("\n}",begin)+2]
    control = list(re.finditer(r"(?m)^(    (?:for|while) \([^\n]*?\))(?= [*a-z{]|$)",body))
    if len(control) != 1:
        raise ValueError(body)
    if name in ("ch_clear","wipe","finish"):
        remaining = "n" if name == "wipe" else "len"
        ptr = "q" if name == "ch_clear" else "p"
        count = "(length-"+remaining+")"
        position = remaining+" <= length && "+ptr+" == pool + start + "+count
        writes = ptr+", "+remaining
        rank = remaining
    else:
        count = "i"
        position = "i <= length && n == length && dst == pool + start"
        writes = "i"
        rank = "length-i"
    value = "(observed >= start && observed < start+"+count+" ? after : before)"
    contract = f"""
    __CPROVER_assigns({writes}, __CPROVER_object_whole(pool))
    __CPROVER_loop_invariant({position})
    __CPROVER_loop_invariant(pool[observed] == {value})
    __CPROVER_decreases({rank})
    """
    ix = control[0].end()
    code = body[:ix]+contract+body[ix:]
    if code.replace(contract,"") != body:
        raise ValueError("Instrumentation changed the function")
    if name == "finish":
        execute = """after = status == CH_OK ? before : 0;
    ok = finish(pool+start, length, status);
    assert(ok == (status == CH_OK));"""
    elif name == "pick":
        execute = """after = (bit & 1U) ? input : before;
    pick(pool+start, source+start, length, bit);
    assert(source[observed] == input);"""
    elif name == "keep":
        execute = """after = (bit & 1U) ? before : 0;
    keep(pool+start, length, bit);"""
    else:
        execute = f"""after = 0;
    {name}(pool+start, length);"""
    return PRE+code+"""
int main(void)
{
    int status = nondet_int(), ok;
    unsigned bit = nondet_unsigned();
    unsigned char input = nondet_byte();
    length = nondet_size();
    start = nondet_size();
    observed = nondet_size();
    __CPROVER_assume(observed < EXTENT);
    __CPROVER_assume(start <= EXTENT && length <= EXTENT-start);
    before = nondet_byte();
    pool[observed] = before;
    source[observed] = input;
    """+execute+"""
    assert(pool[observed] == (observed >= start && observed < start+length ? after : before));
    return 0;
}
"""


if __name__ == "__main__":
    print(render(sys.argv[1]),end="")
