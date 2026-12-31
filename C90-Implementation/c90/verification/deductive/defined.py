"""Additional initialized-read contracts for the field unit."""
from pathlib import Path
import re
import sys
HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import add

def defined(p):
    return r"\initialized("+p+")"

def limb(x,n="CH_LIMBS",start="0"):
    return defined(f"{x} + ({start} .. {n}-1)")

def num(x,n="CH_LIMBS"):
    return limb(x+"->v",n)

COPY = r"""
/*@ requires \valid(dst);
    requires \valid_read(src);
    requires \separated(dst,src);
    requires \initialized(src->v+(0 .. CH_LIMBS-1));
    assigns *dst;
    ensures \initialized(dst->v+(0 .. CH_LIMBS-1));
    ensures \forall integer k; 0 <= k < CH_LIMBS ==> dst->v[k] == src->v[k]; */
static void initialized_copy(ch_num *dst,const ch_num *src)
{
    unsigned i;
    /*@ loop invariant 0 <= i <= CH_LIMBS;
        loop invariant \initialized(&i);
        loop invariant \initialized(dst->v + (0 .. i-1));
        loop invariant \forall integer k; 0 <= k < i ==> dst->v[k] == src->v[k];
        loop assigns i,dst->v[0 .. CH_LIMBS-1];
        loop variant CH_LIMBS-i; */
    for (i = 0; i < CH_LIMBS; ++i) dst->v[i] = src->v[i];
}
"""

# WP 25 keeps separate initialization maps for stack words and memory.
# For this supplemental check only, use a checked per-limb copy at each
# crossing. Each pair is disjoint. The non-initialization run uses the
# original whole-struct assignment at every one of these sites.
ADAPTERS = [
    ("*r = t;","initialized_copy(r,&t);"),
    ("y = c->one;","initialized_copy(&y,&c->one);"),
    ("*r = y;","initialized_copy(r,&y);"),
    ("c->one = z;","initialized_copy(&c->one,&z);"),
    ("c->rr = z;","initialized_copy(&c->rr,&z);"),
    ("target = c->p;","initialized_copy(&target,&c->p);"),
]

def adapt_copy(text):
    old = text
    for original,replacement in ADAPTERS:
        add.check(text.count(original)==1 and replacement not in text,original)
        text = text.replace(original,replacement)
    restored = text
    for original,replacement in ADAPTERS:
        restored = restored.replace(replacement,original)
    add.check(old==restored,"initialization projection")
    return text.replace("#define LOW(x)",COPY+"\n#define LOW(x)")

def field():
    u = add.field()
    def contract(names,pre=(),post=()):
        for name in names.split():
            at = u.spans[name][0]
            text = u.notes[at]
            req = "".join("requires "+p+";\n    " for p in pre)
            end = "".join("    ensures "+p+";\n" for p in post)
            u.notes[at] = text.replace("/*@ ","/*@ "+req).replace(" */","\n"+end+" */")
    def loop(name,scalars,*items):
        start,end = u.spans[name]
        places = sorted(k for k in u.notes if start<k<end and "loop assigns" in u.notes[k])
        add.check(len(places)==len(scalars)==len(items),name)
        for k,variables,conditions in zip(places,scalars,items):
            ann = [defined("&"+x) for x in variables.split()]+list(conditions)
            text = "".join("loop invariant "+x+";\n    " for x in ann)
            u.notes[k] = u.notes[k].replace("loop assigns",text+"loop assigns")
    contract("ch_set",post=[num("a")])
    loop("ch_set",["i y"],[num("a","i")])
    loop("ch_clear",["len q"],[])
    for name,n in (("ch_select","CH_LIMBS"),("select_words","n")):
        contract(name,[num("dst",n),num("src",n)],[num("dst",n)])
    loop("select_words",["i"],[num("dst","n"),num("src","n")])
    contract("ch_lt ch_cmp",[num("a"),num("b")])
    contract("ch_zero ch_bits ch_at",[num("a")])
    loop("ch_lt",["i borrow"],[])
    loop("ch_zero",["i v"],[])
    loop("ch_bits",["n","w k"],[],[])
    contract("ch_read",[limb("in","len"),r"\separated(a,in+(0 .. len-1))"],[num("a")])
    loop("ch_read",["i"],[num("a"),limb("in","len")])
    contract("ch_write",[num("a"),r"\separated(a,out+(0 .. len-1))"],[limb("out","len")])
    loop("ch_write",["i"],[num("a"),limb("out","len","len-i")])
    contract("ch_scale ch_div",[num("a")],[num("a")])
    loop("ch_scale",["i carry"],[num("a")])
    loop("ch_div",["i r"],[num("a")])
    for name,flag in (("add_words","carry"),("sub_words","borrow")):
        both = [num(k,"n") for k in ("a","b")]
        contract(name,both,[num("r","n")])
        loop(name,["i "+flag],both+[num("r","i")])
    contract("ch_iadd ch_isub",[num("a"),num("b")],[num("out")])
    contract("pad",[num("r","n")],[num("r")])
    loop("pad",["n"],[num("r","n")])
    ctx = [defined("&c->words"),limb("c->p.v")]
    mul = ctx+[defined("&c->factor")]
    power = mul+[limb("c->one.v")]
    for name,extra in [("reduce_once",[num("r","c->words")]),("ch_add",[num("a"),num("b")]),
                       ("ch_sub",[num("a"),num("b")]),("ch_half",[num("a")])]:
        contract(name,ctx+extra,[num("r")])
    loop("ch_half",["i carry"],[limb("r->v","c->words","i")])
    contract("ch_mul",mul+[num("a"),num("b")],[num("r")])
    loop("ch_mul",["i","j carry","j carry"],*[ [limb("t.v")] for _ in range(3)])
    contract("ch_sqr ch_norm",mul+[num("a")],[num("r")])
    contract("ch_mont",mul+[num("a"),limb("c->rr.v")],[num("r")])
    contract("power",power+[num("a"),num("k")],[num("r")])
    loop("power",["i"],[limb("y.v")])
    contract("ch_inv",power+[num("a")],[num("r")])
    contract("ch_leg",power+[num("a"),limb("c->half.v")])
    contract("ch_get_sizes",post=[r"\result == 0 ==> "+defined("&s->"+x+"_bytes") for x in ("pk","sk","ct","m")])
    loop("ch_init",["i","i"],[limb("z.v")],[limb("z.v")])
    contract("ch_init",post=[r"\result == 1 ==> "+s for s in
        mul+[limb("c->one.v"),limb("c->two.v"),limb("c->half.v"),limb("c->rr.v")]])
    contract("ch_bound",ctx+[num("a")])
    loop("ch_bound",["i","j carry","i","i"],[limb("square","2*CH_LIMBS")],[limb("square","2*CH_LIMBS")],[],[])
    t = add.adapt_field(u.finish())
    a = "assigns a[0 .. 2*CH_LIMBS-1];"
    b = "assigns *c, *initial;"
    add.check(t.count(a)==t.count(b)==1,"initialization adapters")
    t = t.replace(a,a+"\n    ensures "+limb("a","2*CH_LIMBS")+";")
    t = t.replace(b,b+"".join("\n    ensures \\result == 1 ==> "+s+";" for s in
                                 mul+[limb("c->half.v"),num("initial")]))
    erase = lambda s:re.sub(r"/\*@.*?\*/","",s,flags=re.S)
    add.check(erase(t)==erase(add.annotated("field")),"changed statement")
    return adapt_copy(t)

if __name__=="__main__":
    print(field())

def inline_power():
    # WP 25's initialization map for a call result does not connect it
    # directly to the returned scalar at the loop header. Expose that
    # return by inlining the body. Remove its function-level contract,
    # whose translation as a statement contract would be unsupported.
    # All assertions and invariants in the body remain active.
    text = field()
    pos = text.index("unsigned ch_bits(")
    start = text.rindex("/*@",0,pos)
    contract = text[start:pos]
    add.check(contract.count("*/")==1 and contract.endswith("*/\n") and
              "requires" in contract and "ensures" in contract,"bit-length helper")
    return text[:start]+text[pos:]
