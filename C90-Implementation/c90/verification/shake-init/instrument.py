"""Generate typed proof units from the live Chord sources without editing them."""
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
C90 = HERE.parents[1]


def read(path):
    return path.read_bytes().decode("ascii")


def check(ok, *message):
    if not ok:
        raise ValueError(" ".join(map(str, message)))


def function(source, prefix):
    start = "\n"+prefix+"("
    check(source.count(start) == 1, "definition not unique", prefix)
    a = source.index(start)+1
    text = source[a:source.index("\n}\n", a)+3]
    check(text.count("{") == text.count("}") and "/*@" not in text, "unexpected body", prefix)
    return text


def transform(source, changes):
    """Apply substitutions one by one, checking every forward and reverse site."""
    result = source
    for old, new in changes:
        check(result.count(old) == 1, "unexpected anchor", old)
        result = result.replace(old, new)
    restored = result
    for old, new in reversed(changes):
        check(restored.count(new) == 1, "ambiguous reversal", new)
        restored = restored.replace(new, old)
    check(restored == source, "failed byte-for-byte reconstruction")
    return result


def annotate(body, notes):
    """Apply only ACSL, at full source lines given by 'before' directives."""
    items = re.split(r"^before (.+)\n", notes, flags=re.M)
    check(not items[0].strip() and len(items) >= 3, "missing anchors")
    changes = []
    for line, note in zip(items[1::2], items[2::2]):
        anchor = "\n"+line.replace(r"\n", "\n")+"\n"
        check(note.startswith("/*@") and not re.sub(r"/\*@.*?\*/", "", note, flags=re.S).strip(),
              "unexpected code", note)
        changes.append((anchor, "\n"+note.rstrip()+anchor))
    return transform(body, changes)


def stage():
    # WP independently checks both the bound and the inverse property.
    destinations = [y+5*((2*x+3*y)%5) for x in range(5) for y in range(5)]
    check(sorted(destinations) == list(range(25)), "not a permutation")
    inverse = [destinations.index(k) for k in range(25)]
    table = "".join(f"j=={j}?{v}: " for j, v in enumerate(inverse[:-1])) + str(inverse[-1])
    cells = "\n".join(f"/*@ assert cell{j:02}: x=={j//5} && y=={j%5} ==> "
                      f"{v}==y+5*((2*x+3*y)%5); */" for j, v in enumerate(destinations))
    return table, cells


def shake():
    body = read(C90/"shake.c")
    check("CH_SMALL" not in body+read(C90/"shake.h"), "unexpected limb dependency")
    table, cells = stage()
    notes = read(HERE/"state.acsl").replace("@TABLE@", table).replace("@CELLS@", cells)
    body = annotate(body, notes)
    adapters = read(HERE/"lanes.acsl")
    changes = [
        ("static lane rotate(", adapters+"\nstatic lane rotate("),
        ("static void wipe(void *ptr", "static void wipe_bytes(unsigned char *ptr"),
        ("    memset(a,", "    init_lanes(a,"),
    ] + [("    wipe("+obj+",", "    wipe_lanes("+obj+",") for obj in ("a","b","c","&d")]
    return transform(body, changes)


def ch_bits():
    original = function(read(C90/"field.c"), "unsigned ch_bits")
    # The caller provides a nonzero low word and a top word at most 255.
    bound = "8*CH_PK_MAX"
    thresholds = "\n".join(f"    loop invariant {1<<k} <= w ==> k+{k+1} <= {bound};"
                           for k in range(1,32))
    return annotate(original, r"""before     while (n > 0 && a->v[n - 1] == 0)
/*@ loop invariant n <= CH_LIMBS;
    loop invariant a->v[0] != 0 ==> n > 0;
    loop invariant \initialized(&n);
    loop assigns n;
    loop variant n; */
before     while (w != 0) {
/*@ loop invariant k <= @BOUND@;
    loop invariant w != 0 ==> k < @BOUND@;
    loop invariant w == 0 ==> k > 0;
@THRESHOLDS@
    loop invariant \initialized(&w);
    loop invariant \initialized(&k);
    loop assigns w,k;
    loop variant w; */
before         w >>= 1;
/*@ assert w == 1 ==> (w >> 1) == 0; */
""".replace("@BOUND@", bound).replace("@THRESHOLDS@", thresholds))


def point():
    body = annotate(read(C90/"point.c"), read(HERE/"frame.acsl"))
    contracts = read(HERE/"parameter.acsl").replace("@BITS@", ch_bits())
    return transform(body, [
        ("void ch_param(", contracts+"\nvoid ch_param("),
        ("    memcpy(frame,", "    copy_bytes(frame,"),
        ("    ch_clear(&t,", "    erase_num(&t,"),
        ("    ch_clear(frame,", "    clear_bytes(frame,"),
        ("    ch_clear(raw,", "    clear_bytes(raw,"),
    ])


def series():
    raw = read(C90/"shake.c")
    check("CH_SMALL" not in raw+read(C90/"shake.h"), "unexpected limb dependency")
    prefix = raw[:raw.index("static lane rotate(")]
    half = function(raw, "static unsigned long *half_at")
    body = function(raw, "void ch_shake")
    front = read(HERE/"events.acsl").replace("@@HALF@@", half)
    body = annotate(body, read(HERE/"schedule.acsl"))
    return prefix + read(HERE/"lanes.acsl") + "\n" + front + transform(body, [
        ("    memset(a,", "    init_lanes(a,"),
        ("    wipe(a,", "    wipe_lanes(a,"),
    ])


def main(out):
    for name, make in [("state",shake), ("frame",point), ("schedule",series)]:
        (out/(name+".c")).write_bytes(make().encode("ascii"))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
