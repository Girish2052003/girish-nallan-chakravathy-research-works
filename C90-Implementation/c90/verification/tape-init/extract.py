"""Generate typed WP views while checking the source mapping in both directions."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(path):
    return path.read_bytes().decode("ascii")


def span(text, name):
    hits = list(re.finditer(r"^(?:static )?(?:void|int|size_t) "+name+r"\([^{};]*\)\n\{.*?^\}", text, re.S|re.M))
    require(len(hits) == 1, name)
    return hits[0].group()


def project(text, changes):
    before = text
    for old,new,count in changes:
        require(text.count(old) == count and new not in text, old)
        text = text.replace(old, new)
    restored = text
    for old,new,_ in reversed(changes):
        restored = restored.replace(new, old)
    require(before == restored, "view did not reverse")
    return text


def build():
    tape = read(ROOT/"tape/tape.c")
    field = read(ROOT/"field.c")
    template = read(HERE/"contracts.acsl")
    names = ("ch_tape_keygen_bytes","ch_tape_encaps_bytes","tape_read",
             "ch_tape_keygen","ch_tape_encaps")
    prefix = tape[:tape.index("size_t ch_tape_keygen_bytes(")]
    bodies = {name:span(tape,name) for name in names}
    require(tape == prefix + "\n\n".join(bodies.values())+"\n", "unmapped tape statement")
    bodies["headers"] = prefix
    bodies["ch_get_sizes"] = span(field,"ch_get_sizes")
    for name in ("clear","volatile_clear"):
        extra = []
        invariant = ""
        if name == "clear":
            extra = [("volatile unsigned char *q = (volatile unsigned char *)p;",
                      "unsigned char *q = p;",1)]
            invariant = r"""        loop invariant \initialized(p+(0 .. \at(len,Pre)-len-1));
        loop invariant \forall integer j; 0<=j<\at(len,Pre)-len ==> p[j]==0;
"""
        loop = r"""    /*@ loop invariant len <= \at(len,Pre);
        loop invariant \initialized(&q) && \initialized(&len);
        loop invariant q == p + (\at(len,Pre)-len);
""" + invariant + r"""        loop assigns q,len,p[0 .. \at(len,Pre)-1];
        loop variant len; */
    while (len != 0) {"""
        fn = "erase_bytes" if name == "clear" else "volatile_bytes"
        bodies[name] = project(span(field,"ch_clear"),[
            ("void ch_clear(void *p", "static void "+fn+"(unsigned char *p",1),
            ("    while (len != 0) {", loop,1)]+extra)
    bodies["tape_read"] = project(bodies["tape_read"],[
        ("tape_read(void *state", "tape_read(ch_cursor *state",1),
        ("memcpy(out, cursor->next, n)", "copy_row(out, cursor->next, n)",1)])
    for name in ("ch_tape_keygen","ch_tape_encaps"):
        op = name.split("_")[-1]
        bodies[name] = project(bodies[name],[
            ("ch_checked_"+op+"(","supply_"+op+"(",1),
            ("ch_clear(dst,", "erase_"+op+"(dst,",2),
            ("ch_clear(&cursor,","erase_cursor(&cursor,",1),
            ("ch_clear(tape,","erase_bytes(tape,",1)])
    for name, body in bodies.items():
        marker = "@@"+name+"@@"
        require(template.count(marker) == 1,marker)
        template = template.replace(marker,body)
    require("@@" not in template,"unexpanded input")
    return template


if __name__=="__main__":
    print(build(),end="")
