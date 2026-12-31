"""Generate the validation proof unit from action.c and explicit helper contracts."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def need(test, message):
    if not test:
        raise ValueError(message)


def read(path):
    return path.read_bytes().decode("ascii")


def note(text, anchor, acsl):
    need(text.count(anchor) == 1,anchor)
    return text.replace(anchor,"/*@ "+acsl.strip()+" */\n"+anchor)


def source():
    code = read(ROOT/"action.c")
    prefix = code[:code.index("static void start_curve(")]
    tail = code[code.index("static int collect("):]
    helpers = read(HERE/"helpers.acsl")
    decls = re.findall(r"(?m)^(?:static )?(?:void|int) \w+\([^;]*\);",helpers)
    need(len(decls)==len(set(decls))==11, "helper declarations")
    for decl in decls:
        if decl.startswith("static"):
            need(code.count(decl[:-1]+"\n{")==1,decl)
        else:
            need(read(ROOT/"internal.h").count(decl)==1,decl)
    t = note(tail,"static int collect(",r"""
    requires \valid_read(c) && prepared(c);
    requires \initialized(&c->n) && 1 <= c->n <= CH_MAX_N;
    requires \initialized(c->primes+(0 .. c->n-1));
    requires \valid_read(f) && curve_ready(f);
    requires \valid_read(p) && point_ready(p);
    requires 1 <= count <= c->n;
    requires \valid_read(indices+(0 .. count-1));
    requires \initialized(indices+(0 .. count-1));
    requires \forall integer j; 0 <= j < count ==> indices[j] < c->n;
    requires \valid(seen+(0 .. c->n-1)) && \initialized(seen+(0 .. c->n-1));
    requires \valid(bound) && num(bound);
    requires \separated(c,p,f,indices+(0 .. count-1),seen+(0 .. c->n-1),bound);
    requires \base_addr(c) != \base_addr(seen);
    requires \base_addr(p) != \base_addr(seen);
    requires \base_addr(f) != \base_addr(seen);
    requires \base_addr(indices) != \base_addr(seen);
    requires \base_addr(c) != \base_addr(bound);
    requires \base_addr(p) != \base_addr(bound);
    requires \base_addr(f) != \base_addr(bound);
    requires \base_addr(indices) != \base_addr(bound);
    requires \base_addr(seen) != \base_addr(bound);
    decreases count;
    assigns seen[0 .. c->n-1],*bound;
    ensures state: \initialized(seen+(0 .. c->n-1));
    ensures kept_n: \initialized(&c->n);
    ensures preserved_length: c->n == \old(c->n);
    ensures kept_context: prepared(c);
    ensures product: num(bound);
    ensures code: -1 <= \result <= 1;""")
    for start,inv,variant in (
        ("    for (i = 0; i < mid;","i <= mid","mid-i"),
        ("    for (i = mid; i < count;","mid <= i <= count","count-i")):
        before = "" if variant == "mid-i" else r"""
        loop invariant intact_field: prepared(c);
        loop invariant seen_through: \initialized(seen+(0 .. c->n-1));
        loop invariant lengths: c->n == \at(c->n,Pre);
        loop invariant entries: \forall integer j; 0 <= j < count ==> indices[j] < c->n;
        loop invariant index_ready: \initialized(indices+(0 .. count-1));
        loop invariant primes_ready: \initialized(c->primes+(0 .. c->n-1));"""
        t = note(t,start,rf"""
        loop invariant {inv};{before}
        loop invariant \initialized(&i);
        loop invariant num(&k);
        loop assigns i,k;
        loop variant {variant};""")
    t = note(t,"    result = collect(c, f,",r"""assert smaller_right: 1 <= count - mid < count;""")
    t = note(t,"    if (result != 0) return result;",r"assert context_next: prepared(c);")
    t = note(t,"    return collect(c,",r"""assert smaller_left: 1 <= mid < count;""")
    t = note(t,"int ch_valid(",r"""
    requires \valid_read(c) && \initialized(&c->n);
    requires c->n != 0 && c->n <= CH_MAX_N ==> prepared(c);
    requires c->n != 0 && c->n <= CH_MAX_N ==> \valid_read(&c->order);
    requires c->n != 0 && c->n <= CH_MAX_N ==> \valid_read(&c->one);
    requires c->n != 0 && c->n <= CH_MAX_N ==> \initialized(c->primes+(0 .. c->n-1));
    requires c->n != 0 && c->n <= CH_MAX_N ==> \valid_read(a);
    requires c->n != 0 && c->n <= CH_MAX_N ==> \separated(c,a);
    requires c->n != 0 && c->n <= CH_MAX_N ==> num(a);
    assigns \nothing;
    ensures rejected_length: (\old(c->n) == 0 || \old(c->n) > CH_MAX_N) ==> \result == 0;
    ensures bit: 0 <= \result <= 1;""")
    t = note(t,"    for (i = 0; i < c->n; ++i) seen",r"""
    loop invariant i <= c->n;
    loop invariant \initialized(&i);
    loop invariant seeds: num(&c->one) && num(&c->two);
    loop invariant first_ctx: prepared(c);
    loop invariant first_curve: curve_ready(&f);
    loop invariant n_first_ready: \initialized(&c->n);
    loop invariant n_first: c->n == \at(c->n,Pre);
    loop invariant seen_prefix: \initialized(seen+(0 .. i-1));
    loop assigns i,seen[0 .. c->n-1];
    loop variant c->n-i;""")
    t = note(t,"    ch_set(&bound,",r"assert initialized_seen: \initialized(seen+(0 .. \at(c->n,Pre)-1));")
    t = note(t,"    p.x = c->two;",r"assert pre_f: curve_ready(&f);")
    t = note(t,"    p.x = c->two;",r"assert pre_x: prepared(c);")
    t = note(t,"    p.z = c->one;",r"assert pre_z: prepared(c);")
    t = note(t,"    p.x = c->two;",r"assert seed_x: num(&c->two);")
    t = note(t,"    p.z = c->one;",r"assert seed_z: num(&c->one);")
    t = note(t,"        t = bound;",r"assert copy_from_bound: num(&bound);")
    t = note(t,"        ch_scale(&t, 4);",r"assert copy_ctx: prepared(c);")
    t = note(t,"        ch_scale(&t, 4);",r"assert copy_curve: curve_ready(&f);")
    t = note(t,"        ch_scale(&t, 4);",r"assert copy_to_t: num(&t);")
    t = note(t,"        if (!multiple(c, &q, &p, &t, &f))",r"assert scaled_bound: num(&bound);")
    t = note(t,"        if (!count) return 0;",r"assert compact_ready: prepared(c);")
    t = note(t,"        ch_add(c, &p.x,",r"assert kept_seen: \initialized(seen+(0 .. \at(c->n,Pre)-1));")
    t = note(t,"    while (!ch_zero",r"""
    loop invariant scan_ctx: prepared(c);
    loop invariant scan_curve: curve_ready(&f);
    loop invariant n_scan_ready: \initialized(&c->n);
    loop invariant n_scan: c->n == \at(c->n,Pre);
    loop invariant seen_active: \initialized(seen+(0 .. \at(c->n,Pre)-1));
    loop invariant product_ready: num(&bound);
    loop invariant x_ready: num(&p.x);
    loop invariant z_ready: num(&p.z);
    loop assigns i,count,t,bound,p.x,q,indices[0 .. CH_MAX_N-1],seen[0 .. CH_MAX_N-1],result;""")
    t = note(t,"        for (i = 0; i < c->n; ++i)\n",r"""
        loop invariant count <= i <= c->n;
        loop invariant \initialized(&i) && \initialized(&count);
        loop invariant list_primes: \initialized(c->primes+(0 .. c->n-1));
        loop invariant list_separated: \separated(c,indices+(0 .. CH_MAX_N-1));
        loop invariant list_ctx: \initialized(&c->words) && 1 <= c->words <= CH_LIMBS &&
              \initialized(&c->factor) && num(&c->p) && num(&c->one) && num(&c->two) &&
              num(&c->half) && num(&c->order);
        loop invariant list_bound: num(&bound);
        loop invariant list_n: \initialized(f.n.v+(0 .. CH_LIMBS-1));
        loop invariant list_d: \initialized(f.d.v+(0 .. CH_LIMBS-1));
        loop invariant list_x: \initialized(p.x.v+(0 .. CH_LIMBS-1));
        loop invariant list_curve: curve_ready(&f);
        loop invariant list_q: point_ready(&q);
        loop invariant n_list_ready: \initialized(&c->n);
        loop invariant n_list: c->n == \at(c->n,Pre);
        loop invariant z_list: \initialized(p.z.v+(0 .. CH_LIMBS-1));
        loop invariant seen_list: \initialized(seen+(0 .. \at(c->n,Pre)-1));
        loop invariant indices_prefix: \initialized(indices+(0 .. count-1));
        loop invariant recorded: \forall integer j; 0 <= j < count ==> indices[j] < \at(c->n,Pre);
        loop assigns i,count,indices[0 .. CH_MAX_N-1];
        loop variant c->n-i;""")
    need(re.sub(r"/\*@.*?\*/\n","",t,flags=re.S)==tail,"changed source")
    # Keep every call intact. The neutral + 0 lets WP 25 track the
    # assignment of a returned scalar to a named automatic object.
    matches = re.findall(r"result = collect\([^;\n]+\)", t)
    need(len(matches)==2, "return sites")
    projected = t
    for call in matches:
        need(projected.count(call+";")==1,call)
        projected = projected.replace(call+";",call+" + 0;")
    need(projected.replace(" + 0;",";")==t,"scalar projection")
    copies = (
        ("p.x = c->two;", "copy_num(&p.x,&c->two,c,&f,&bound);"),
        ("p.z = c->one;", "copy_num(&p.z,&c->one,c,&f,&bound);"),
        ("t = bound;", "copy_num(&t,&bound,c,&f,&bound);"),
    )
    before = projected
    for old,new in copies:
        need(projected.count(old)==1 and new not in projected,old)
        projected = projected.replace(old,new)
    check = projected
    for old,new in copies:
        check = check.replace(new,old)
    need(check==before,"structure copies")
    branch = "        if (result != 0) return result > 0;"
    observer = "        view_inputs(&p,&f);\n"
    need(helpers.endswith("static void view_inputs(const point *p, const curve *f)\n"
                          "{\n    (void)p;\n    (void)f;\n}\n"),"observer body")
    need(projected.count(branch)==1 and observer not in projected,"observation")
    witnessed = projected.replace(branch,observer+branch)
    need(witnessed.replace(observer,"")==projected,"observation identity")
    projected = witnessed
    calls = r"\bcollect\([^;\n]+\)"
    native = re.findall(calls,tail)
    need(len(native)==3 and native==re.findall(calls,projected),"collector calls")
    unit = prefix+helpers+projected
    need(not re.search(r"\b(?:admit|admitted|axiom|ghost|admit_check)\b",unit),"extra premise")
    return unit


if __name__=="__main__":
    print(source(),end="")
