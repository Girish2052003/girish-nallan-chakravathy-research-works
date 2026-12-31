"""Generate a WP unit and comparison harness directly from the C90 sources."""
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"deductive"))
import add
import defined

CHORD = "append pop message exponents fold base_action translate apply_pad hash encrypt unpack".split()
FIELD = "ch_set ch_lt ch_read ch_write add_words sub_words ch_iadd ch_isub".split()
EXTERNAL = "ch_select ch_mont ch_norm ch_add ch_sub ch_half".split()
ADAPTERS = ["copy_bytes", "zero_bytes", "initialized_copy", "write_segment", "copy_packet", "initialized_pair"]
FUNCTIONS = CHORD + FIELD + ADAPTERS
PAIR = "typedef struct { ch_num x, y; } pair;"
COPIES = {
    "pop": ("*v = t;", "initialized_copy(v,&t);"),
    "translate": ("*v = u;", "initialized_copy(v,&u);"),
    "encrypt": ("w.body = *m;", "initialized_pair(&w.body,m);"),
}
# Expose scalar return assignments to WP 25's initialization map.
# Every wrapped call has a Boolean return contract.
STATUS = [(" = " + call + ";", " = (" + call + " != 0);") for call in (
    "ch_act(c, u, u, e)", "ch_act(c, &w.u, &w.a, e)", "base_action(c, &w.v, w.e)", "ch_lt(v, pad)")]
CALLS = (
    ("const unsigned char *pk, const unsigned char *m)\n{",
     "const unsigned char *pk, const unsigned char *m,\n"
     "                 const unsigned char *held, size_t count)\n{"),
    ("hash(c, w.raw, glen, 71, pk, w.msg);",
     "hash(c, w.raw, glen, 71, pk, w.msg, pk, 0);"),
    ("hash(c, key, CH_KEY_BYTES, 72, pk, w.msg);",
     "hash(c, key, CH_KEY_BYTES, 72, pk, w.msg, ct, len);"),
    ("ch_write(b, m, &c->half);", "write_segment(b, m, &c->half, b, 0);"),
    ("ch_write(out + n - m, m, v);", "write_segment(out + n - m, m, v, out, n - m);"),
    ("ch_write(out + n - c->sizes.pk_bytes, c->sizes.pk_bytes, &m->x);",
     "write_segment(out + n - c->sizes.pk_bytes, c->sizes.pk_bytes, &m->x, out, n - c->sizes.pk_bytes);"),
    ("memcpy(acc, out, n);", "copy_bytes(acc, out, n, 0);"),
    ("memcpy(tmp, ct, len);", "copy_bytes(tmp, ct, len, 0);"),
    ("memcpy(frame, prefix, sizeof prefix);", "copy_bytes(frame, prefix, sizeof prefix, 0);"),
    ("memcpy(frame + off, pk, c->sizes.pk_bytes);", "copy_bytes(frame + off, pk, c->sizes.pk_bytes, off);"),
    ("memcpy(frame + off, m, c->sizes.m_bytes);", "copy_bytes(frame + off, m, c->sizes.m_bytes, off);"),
    ("memcpy(ct + len - salt, w.raw + glen - salt, salt);",
     "copy_packet(ct + len - salt, w.raw + glen - salt, salt, ct, len - salt);"),
)
NIBBLE = ("v |= (((unsigned)a[n-1-k/8] >> (k%8)) & 1U) << j;",
          "v = nibble(v, ((unsigned)a[n-1-k/8] >> (k%8)) & 1U, j);")


def exact(text, a, b):
    add.check(text.count(a) == 1, a)
    return text.replace(a, b)

def uncomment(text):
    return re.sub(r"/\*@.*?\*/\n", "", text, flags=re.S)

def write_segment(full):
    """Also check the same writer with the previous bytes still in scope."""
    old = "void ch_write(unsigned char *out, size_t len, const ch_num *a)"
    new = "static void write_segment(unsigned char *out, size_t len, const ch_num *a, " \
          "unsigned char *base, size_t kept)"
    s = exact(full, old, new)
    s = exact(s, "/*@ requires", r"""/*@ requires kept <= CH_CT_MAX;
    requires out == base + kept;
    requires \valid(base + (0 .. kept+len-1));
    requires \initialized(base + (0 .. kept-1));
    requires""")
    s = exact(s, " */\nstatic void", r"""    ensures combined: \initialized(base + (0 .. kept+len-1));
 */""".rstrip() + "\nstatic void")
    s = exact(s, "loop assigns", r"""loop invariant \initialized(base + (0 .. kept-1));
    loop invariant written: \initialized(base + (kept+len-i .. kept+len-1));
    loop assigns""")
    add.check(uncomment(exact(s, new, old)) == uncomment(full), "writer changed")
    return s

def field():
    src = defined.field()
    original = add.source("field").read_text()
    macro = next(l for l in original.splitlines() if l.startswith("#define LOW("))
    out = [macro]
    for name in FIELD + EXTERNAL:
        head = re.search(r"(?m)^(?:static )?(?:void|unsigned|unsigned long) "+name+r"\(",src)
        start = src.rindex("/*@",0,head.start())
        end = src.index("\n}",head.end())+2
        full = src[start:end]
        add.check(uncomment(full) in original,name)
        if name in EXTERNAL:
            full = full[:full.index("\n{")]+";"
        out.append(full)
        if name == "ch_write":
            out.append(write_segment(full))
    return "\n\n".join(out)+"\n"

def chord():
    u = add.chord()
    def contract(name,pre,changes,result):
        del u.notes[u.spans[name][0]]
        u.contract(name,";".join(pre),changes,"|".join(result))
    def loop(name,index,scalars,*extra):
        a,b = u.spans[name]
        places=sorted(at for at in u.notes if a<at<b and "loop assigns" in u.notes[at])
        pos = places[index]
        terms = [init("&"+x) for x in scalars.split()] + list(extra)
        ins = "".join("loop invariant "+x+";\n    " for x in terms)
        u.notes[pos]=exact(u.notes[pos],"loop assigns",ins+"loop assigns")

    num = defined.num
    init = defined.defined
    arr = defined.limb
    half=arr("c->half.v")
    pk = "c->sizes.pk_bytes"
    msg = "c->sizes.m_bytes"
    ct = "c->sizes.ct_bytes"
    e = ["\\valid_read(e+(0..c->n-1))",arr("e","c->n"),"digits(e,c->n)"]
    c = [r"\valid_read(c)","ready(c)","ctx_init(c)"]
    flag = r"0 <= \result <= 1"
    m = [arr("m->"+k+".v") for k in ("x","y")]
    body = [arr("body->"+k+".v") for k in ("x","y")]
    sep = lambda *xs: r"\separated("+",".join(xs)+")"
    valid = lambda x,n: r"\valid("+x+"+(0.."+n+"-1))"
    read = lambda x,n: r"\valid_read("+x+"+(0.."+n+"-1))"

    contract("append",[r"\valid_read(c)",init("&"+pk),half, r"0 < c->sizes.pk_bytes <= CH_PK_MAX",
        r"c->sizes.pk_bytes <= n <= CH_CT_MAX",valid("acc","n"),r"\valid_read(v)",num("v"),
        arr("acc","n-"+pk),arr("acc","n","n-"+pk)],
        "acc[0..n-1]",[arr("acc","n")])
    loop("append",0,"i",arr("out","n"))
    loop("append",1,"j carry",arr("out","n"))
    loop("append",2,"j carry",arr("out","n"))

    contract("pop",[r"\valid_read(c)",half,r"0 < n <= CH_CT_MAX",valid("a","n"),r"\valid(v)",
        sep("c","v","a+(0..n-1)"),arr("a","n")],"*v,a[0..n-1]",[num("v"),arr("a","n")])
    loop("pop",0,"i",num("v"),arr("a","n"))
    loop("pop",1,"j q",num("v"),arr("a","n"))

    widths = [r"\valid_read(c)",init("&"+pk),init("&"+msg),"0 < "+pk+" <= CH_PK_MAX",
              pk+" <= "+msg+" <= CH_M_MAX"]
    contract("message",widths+[half,valid("out",msg),r"\valid_read(m)",sep("c","out+(0.."+msg+"-1)","m")]+m,
        "out[0..c->sizes.m_bytes-1]",[arr("out",msg)])
    contract("exponents",[r"\valid_read(c)",init("&c->n"),r"0 < c->n <= CH_MAX_N",valid("e","c->n"),
        read("a","n"),arr("a","n"),sep("c","e+(0..c->n-1)","a+(0..n-1)"),"offset <= 1024",
        "4*c->n+offset <= 8*n","n <= CH_G_MAX"],"e[0..c->n-1]",[arr("e","c->n"),"digits(e,c->n)"])
    loop("exponents",0,"i",arr("e","i"))
    loop("exponents",1,"j v")

    contract("fold",[r"\valid_read(c)",init("&c->words"),"1 <= c->words <= CH_LIMBS",
             arr("c->p.v"),init("&c->factor"),r"\valid(a)",sep("c","a"),num("a")],"*a",[num("a")])
    contract("base_action",c+[r"\valid(u)",sep("c","u","e+(0..c->n-1)")]+e,"*u",[num("u"),flag])
    contract("translate",[r"\valid_read(c)",half,r"\valid(v)",r"\valid_read(pad)",sep("c","v","pad"),num("v"),num("pad")],
             "*v",[num("v")])
    contract("apply_pad",c+[r"\valid(body)",r"\valid_read(peer)",sep("c","body","peer","e+(0..c->n-1)"),
        num("peer")]+body+e,"*body",body+[flag])
    contract("hash",widths+[init("&c->profile"),read("pk",pk),arr("pk",pk),read("m",msg),arr("m",msg),valid("out","n"),"0 < n <= CH_G_MAX",
        read("held","count"),arr("held","count"),sep("out+(0..n-1)","held+(0..count-1)"),
        sep("c","out+(0..n-1)","pk+(0.."+pk+"-1)","m+(0.."+msg+"-1)")],
        "out[0..n-1]",[arr("out","n"),arr("held","count")])
    contract("encrypt",c+[valid("ct",ct),valid("key","CH_KEY_BYTES"),read("pk",pk),arr("pk",pk),
        r"\valid_read(u)",num("u"),r"\valid_read(m)",
        sep("c","ct+(0.."+ct+"-1)","key+(0..CH_KEY_BYTES-1)","pk+(0.."+pk+"-1)","u","m")]+m,
        "ct[0..c->sizes.ct_bytes-1],key[0..CH_KEY_BYTES-1]",[arr("ct",ct),arr("key","CH_KEY_BYTES"),flag])
    contract("unpack",c+[read("ct",ct),arr("ct",ct),r"\valid(v)",r"\valid(body)",sep("c","v","body","ct+(0.."+ct+"-1)")],
             "*v,*body",[num("v")]+body+[flag])
    loop("unpack",0,"i bad")
    u.at("apply_pad","if (sender)", "assert success_bit: 0 <= ok <= 1;")
    u.at("encrypt","memset(ct", "assert success_bit: 0 <= ok <= 1;")
    for i in range(3):
        u.at("encrypt", "append(c, ct, len,", r"assert kept_pk: \initialized(pk+(0..c->sizes.pk_bytes-1));", i)
    u.at("encrypt","hash(c, key", r"assert packet: \initialized(ct+(0..len-1));")
    u.finish()
    out=[]
    for name in CHORD:
        start=u.spans[name][0]
        end=u.text.index("\n}",start)+2
        text=u.text[start:end]
        for pos,note in sorted(u.notes.items(),reverse=True):
            if start<=pos<end:
                x = pos-start
                text = text[:x]+note+text[x:]
        add.check(uncomment(text)==u.text[start:end],name)
        out.append(text)
    text = "\n\n".join(out)+"\n"
    original = uncomment(text)
    interventions = []
    for typ,sig in (("pad_work","static int apply_pad("),("encrypt_work","static int encrypt(")):
        start = text.index("    struct {", text.index(sig))
        definition = text[start:text.index("} w;",start)+1].strip()
        interventions.append((typ, definition))
        text=add.local_erase(text,typ,sig)
    text = text.replace("ch_clear(&","erase_num(&").replace("ch_clear(","clear_bytes(")
    changes = [*STATUS, *CALLS, *COPIES.values(), NIBBLE]
    for old,new in changes:
        text = exact(text,old,new)
    text = text.replace("memset(","zero_bytes(")
    restored = uncomment(text).replace("zero_bytes(","memset(")
    for old,new in reversed(changes):
        restored = exact(restored,new,old)
    restored = restored.replace("erase_num(","ch_clear(").replace("clear_bytes(","ch_clear(")
    for typ,definition in interventions:
        preamble = (f"typedef {definition} {typ};\n"
                    f"void erase_{typ}({typ} *p, size_t n);\n")
        restored = exact(restored,preamble,"")
        restored = exact(restored,typ+" w;",definition+" w;")
        restored = exact(restored,"erase_"+typ+"(", "ch_clear(")
    add.check(restored == original, "could not restore the extracted C")
    return text


def scalar_contract():
    # The same expression and signature also appear in deductive's case split.
    proof = add.expand_byte(add.chord().finish())
    head = proof.index("static unsigned nibble(")
    contract = proof[proof.rindex("/*@",0,head):proof.index("\n{",head)]
    add.check("return v | (b << j);" in proof and NIBBLE[1] in proof, "nibble cut")
    return exact(contract,"static unsigned","unsigned")+";"


def fill(template, items):
    text = (HERE / template).read_text(encoding="ascii")
    for marker,value in items.items():
        text = exact(text,"@@"+marker+"@@",value)
    add.check("@@" not in text,template)
    return text


# WP 25 tracks the initialization map of a local structure as a whole,
# losing information about its siblings on a member write. Split these
# non-escaping work objects into disjoint local variables of the same
# types. Reject changes to member names, declarations and clear sites.
STRUCTS = {
    "pad_work": ("struct { ch_num zero, a, b, u, v, t; }", "zero a b u v t"),
    "encrypt_work": ("""struct {
        unsigned char raw[CH_G_MAX], msg[CH_M_MAX];
        signed char e[CH_MAX_N];
        ch_num v;
        pair body;
    }""", "raw msg e v body"),
}
LOCALS = sorted({"w_"+field for _, fields in STRUCTS.values() for field in fields.split()})


def split_work(text):
    original = text
    changes = []
    add.check(not re.search(r"\bw_\w+", text), "conflicting local name")
    for typ, (decl, fields) in STRUCTS.items():
        add.check(text.count(f"typedef {decl} {typ};") == 1, typ)
        members = fields.split()
        body = decl.removeprefix("struct {").removesuffix("}").strip().replace("\n        ", "\n    ")
        for name in members:
            body, n = re.subn(r"\b" + name + r"\b", "w_" + name, body)
            add.check(n == 1, name)
        wipes = []
        for field in members:
            x = "w_" + field
            if field in ("raw","msg","e"):
                clear = "erase_digits" if field == "e" else "clear_bytes"
                wipes.append(f"{clear}({x}, sizeof {x});")
            else:
                for part in ([".x",".y"] if field == "body" else [""]):
                    wipes.append(f"erase_num(&{x}{part}, sizeof {x}{part});")
        changes.extend([(typ+" w;",body),("erase_"+typ+"(&w, sizeof w);","\n    ".join(wipes))])
    for old,new in changes:
        text=exact(text,old,new)
    text=text.replace("w.", "w_")
    add.check(not re.search(r"\bw\b", text), "unexpected whole object use")
    restored=text
    for old,new in reversed(changes):
        restored=exact(restored,new,old)
    add.check(restored.replace("w_", "w.") == original, "member projection")
    return text


def pair_copy():
    return (HERE / "pair.acsl").read_text(encoding="ascii")


def wp_source():
    add.check(add.source("chord").read_text().count(PAIR)==1, "pair declaration")
    bitand = add.LAWS.split("    lemma bitor:",1)[0].strip() + "\n    lemma masked:" + \
        add.LAWS.split("    lemma masked:",1)[1].split("    lemma zeroand:",1)[0].strip()+" */"
    text = fill("helpers.acsl", {"PAIR":PAIR, "BITAND":bitand,"PROFILE":add.PROFILE,"FIELD":field(),
                                "COPY":defined.COPY + "\n" + pair_copy(),
                                "NIBBLE":scalar_contract()}) + "\n" + split_work(chord())
    # Keeping each initialized context range separate makes it possible
    # to prove frame preservation one field at a time after a limb write.
    ranges = text.split('predicate ctx_init{L}(ch_ctx *c) =', 1)[1].split(';\n*/', 1)[0].split('&&')
    add.check(len(ranges) == 16 and text.count("requires ctx_init(c);") == 6, "context definition")
    preconditions = "\n    ".join(f"requires init_{i}: {part.strip()};" for i, part in enumerate(ranges))
    text = text.replace("requires ctx_init(c);", preconditions)
    # WP's by-reference model needs the context reads to be visible
    # directly, including the upper bound of the active prime array.
    sizes = add.PROFILE.split("predicate good_sizes{L}(integer p, ch_sizes *s) =", 1)[1]
    sizes = sizes.split(";\n", 1)[0].strip().replace("s->", "c->sizes.").replace("(p ==", "(c->profile ==")
    ready = add.PROFILE.split("predicate ready{L}(ch_ctx *c) =",1)[1].split(";\n*/",1)[0].strip()
    ready = exact(ready, "good_sizes(c->profile,&c->sizes)", "(" + sizes + ")")
    add.check(text.count("requires ready(c);") == 6 and sizes.count("c->profile") == 3, "ready")
    text = text.replace("requires ready(c);", "requires context_ready: "+ready+";")
    add.check(not re.search(r"\b(?:assumes|axiom|admit|admitted|ghost|admit_check)\b",text),
              "unexpected specification form")
    return text


def bridge():
    body = chord()
    declarations = [f"typedef {decl} {typ};" for typ,(decl,_) in STRUCTS.items()]
    add.check(all(d in body for d in declarations), "work declarations")
    items = {"PAIR": PAIR, "WORK": "\n".join(declarations), "COPY": defined.COPY + "\n" + pair_copy(),
             "TERM":NIBBLE[0], "TERM_COPY":NIBBLE[1]}
    for name,(old,new) in COPIES.items():
        items[name.upper()]=old
        items[name.upper()+"_COPY"]=new
    return fill("bridge.in",items)


if __name__=="__main__":
    add.check(len(sys.argv)==2 and sys.argv[1] in ("wp","bridge"),"use wp or bridge")
    print(wp_source() if sys.argv[1]=="wp" else bridge(),end="")
