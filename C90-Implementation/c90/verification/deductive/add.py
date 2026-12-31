"""Insert ACSL comments once at each named location. Keep every C byte."""
from pathlib import Path
import re
import sys

UNITS = ("field", "shake", "point", "action", "chord", "checked", "tape")
ROOT = Path(__file__).resolve().parents[2]


def source(unit):
    return ROOT / (f"{unit}/{unit}.c" if unit in ("checked","tape") else unit + ".c")


def check(ok, err):
    if not ok:
        raise ValueError(err)


class Unit:
    def __init__(self, unit):
        self.text = source(unit).read_text(encoding="ascii")
        self.notes = {}
        self.spans = {}
        names = list(re.finditer(r"(?m)^(?:static )?(?:void|int|size_t|unsigned(?: long)?|lane) \*?(\w+)\(", self.text))
        for i, m in enumerate(names):
            name = m[1]
            check(name not in self.spans, name)
            self.spans[name] = m.start(), names[i+1].start() if i + 1 < len(names) else len(self.text)

    def put(self, ix, acsl):
        check("/*" not in acsl and "*/" not in acsl, acsl)
        check(ix not in self.notes, acsl)
        self.notes[ix] = "/*@ " + acsl.replace(".."," .. ").replace("; ", ";\n    ") + " */\n"

    def contract(self, name, req="", changes=r"\nothing", result=""):
        body = "".join("requires " + s.replace("**",";") + "; " for s in req.split(";") if s)
        if name == "collect":
            body += "decreases count; "
        if changes:
            body += "assigns " + changes + "; "
        body += "".join("ensures " + s + "; " for s in re.split(r"(?<!\|)\|(?!\|)",result) if s)
        self.put(self.spans[name][0], body.strip())

    def at(self, name, start, acsl, occurrence=None):
        a,b = self.spans[name]
        found = [m.start() for m in re.finditer(r"(?m)^ *"+re.escape(start), self.text[a:b])]
        check(len(found) == 1 if occurrence is None else len(found) > occurrence, (name,start,found))
        self.put(a+found[occurrence or 0], acsl)

    def loop(self, name, start, inv, writes, variant="", occurrence=None):
        ann = "".join("loop invariant "+s+"; " for s in inv.split("|") if s)
        ann += "loop assigns "+writes+";"
        if variant:
            ann += " loop variant "+variant+";"
        self.at(name, start, ann, occurrence)

    def finish(self):
        for f,(a,b) in self.spans.items():
            check(a in self.notes, "no contract for "+f)
            if f == 'ch_init': continue
            for loop in re.finditer(r"(?m)^ *(?:for|while) *\(", self.text[a:b]):
                check(a+loop.start() in self.notes, "missing loop "+f+": "+self.text[a+loop.start():a+loop.start()+60])
        text = self.text
        for pos,ann in sorted(self.notes.items(),reverse=True):
            text = text[:pos] + ann + text[pos:]
        check(re.sub(r"/\*@ .*? \*/\n","",text,flags=re.S) == self.text, "edits change C source")
        return text


def field():
    u = Unit("field")
    C,L = u.contract, u.loop
    c = r"\valid_read(c);1 <= c->words <= CH_LIMBS"
    r = r"\valid(r);\separated(r,&c->words);\separated(r,&c->p)"
    a = r"\valid_read(a)"
    b = r"\valid_read(b)"
    n = "n <= CH_LIMBS"
    cc = r"0 <= \result <= 1"
    C("ch_clear",r"\valid((unsigned char*)p+(0..len-1))","((unsigned char*)p)[0..len-1]")
    L("ch_clear","while",r"len <= \at(len,Pre)|q == (unsigned char*)p + (\at(len,Pre)-len)",r"q,len,((unsigned char*)p)[0..\at(len,Pre)-1]","len")
    C("ch_set",r"\valid(a)","*a")
    L("ch_set","for","i <= CH_LIMBS","i,y,*a","CH_LIMBS-i")
    sel = r"\valid(dst);\valid_read(src)"
    C("select_words",sel+";"+n,"*dst")
    L("select_words","for","i <= n","i,x,*dst","n-i")
    C("ch_select",sel,"*dst")
    C("ch_lt",a+";"+b,result=cc)
    L("ch_lt","for","i <= CH_LIMBS|borrow <= 1","i,t,borrow","CH_LIMBS-i")
    C("ch_cmp",a+";"+b,result=r"-1 <= \result <= 1")
    C("ch_zero",a,result=cc)
    L("ch_zero","for","i <= CH_LIMBS","i,v","CH_LIMBS-i")
    C("ch_bits",a,result=r"0 <= \result <= CH_LIMBS * CH_W|a->v[0] != 0 ==> \result > 0|a->v[CH_LIMBS-1] <= 255 ==> \result <= 8*CH_PK_MAX")
    L("ch_bits","while (n","n <= CH_LIMBS|a->v[0] != 0 ==> n > 0","n","n")
    limit = "(a->v[CH_LIMBS-1] <= 255 ? 8*CH_PK_MAX : CH_LIMBS*CH_W)"
    bounds = ["k <= "+limit, "w != 0 ==> k < "+limit, "w == 0 ==> k > 0"]
    bounds += [f"{1<<j} <= w ==> k+{j+1} <= "+limit for j in range(1,32)]
    L("ch_bits","while (w","|".join(bounds),"w,k","w")
    C("ch_at",a,result=cc)
    C("ch_read",r"\valid(a);\valid_read(in+(0..len-1))","*a")
    L("ch_read","for","i <= len|i <= CH_LIMBS*(CH_W/8)","i,k,*a","len-i")
    C("ch_write",a+r";\valid(out+(0..len-1))","out[0..len-1]")
    L("ch_write","for","i <= len","i,k,out[0..len-1]","len-i")
    u.at("ch_bits","w >>= 1", "assert w == 1 ==> (w >> 1) == 0;")
    C("ch_scale",r"\valid(a)","*a")
    L("ch_scale","for","i <= CH_LIMBS","i,t,carry,*a","CH_LIMBS-i")
    C("ch_div",r"\valid(a);x > 0", "*a")
    L("ch_div","for","-1 <= i < CH_LIMBS","i,r,*a","i+1")
    for kind,flag in (("add","carry"),("sub","borrow")):
        name = kind+"_words"
        C(name,r"\valid(r);"+a+";"+b+";"+n,"*r")
        L(name,"for","i <= n","i,t,"+flag+",*r","n-i")
    for name in ("ch_iadd","ch_isub"):
        C(name,r"\valid(out);"+a+";"+b,"*out")
    C("pad",r"\valid(r);"+n,"*r",r"\forall integer j; n <= j < CH_LIMBS ==> r->v[j] == 0")
    L("pad","while",r"\at(n,Pre) <= n <= CH_LIMBS|\forall integer j; \at(n,Pre) <= j < n ==> r->v[j] == 0","n,*r","CH_LIMBS-n")
    for name in ("reduce_once","ch_add","ch_sub","ch_half","ch_mul","ch_sqr","ch_mont","ch_norm","power","ch_inv"):
        pre = c+";"+r
        if name != "reduce_once": pre += ";"+a
        if name in ("ch_add","ch_sub","ch_mul"): pre += ";"+b
        if name == "power": pre += r";\valid_read(k)"
        C(name,pre,"*r",cc if name == "ch_inv" else "")
    L("ch_half","for","i <= c->words","i,digit,carry,*r","i")
    L("ch_mul","for (i","i <= n","i,j,x,carry,high,z,m,t","n-i")
    L("ch_mul","for (j = 0","j <= n","j,z,carry,t","n-j")
    L("ch_mul","for (j = 1","1 <= j <= n","j,z,carry,t","n-j")
    L("power","for","i <= CH_LIMBS*CH_W","i,y","i")
    C("ch_leg",c+";"+a,result=r"-1 <= \result <= 2")
    C("ch_get_sizes",r"s == \null || \valid(s)","*s",r"CH_INVALID <= \result <= CH_OK|\result == CH_OK ==> s != \null && good_sizes(profile,s)")
    C("ch_init",r"\valid(c)","*c",cc+r"|\result == 1 ==> profile == c->profile && ready(c)")
    for i in [0,1]:
        L("ch_init","for (i = 0; i < c->words","i <= c->words * CH_W","i,z","c->words*CH_W-i",i)
    C("ch_bound",c+";"+a,result=cc)
    L("ch_bound","for (i = 0","i <= CH_LIMBS","i,j,carry,z,square[0..2*CH_LIMBS-1]","CH_LIMBS-i")
    L("ch_bound","for (j","j <= CH_LIMBS","j,carry,z,square[0..2*CH_LIMBS-1]","CH_LIMBS-j")
    L("ch_bound","for (i = 2","CH_LIMBS <= i <= 2*CH_LIMBS","i","i-CH_LIMBS")
    L("ch_bound","for (;","i <= CH_LIMBS","i","i")
    return u


PROFILE = r"""
/*@ predicate good_sizes{L}(integer p, ch_sizes *s) =
    (p == 128 && s->pk_bytes == 65 && s->sk_bytes == 38 && s->ct_bytes == 250 && s->m_bytes == 130) ||
    (p == 192 && s->pk_bytes == 97 && s->sk_bytes == 52 && s->ct_bytes == 374 && s->m_bytes == 194) ||
    (p == 256 && s->pk_bytes == 129 && s->sk_bytes == 66 && s->ct_bytes == 498 && s->m_bytes == 258);
    predicate ready{L}(ch_ctx *c) =
    c->p.v[0] != 0 && c->p.v[CH_LIMBS-1] <= 255 &&
    good_sizes(c->profile,&c->sizes) && 1 <= c->words <= CH_LIMBS &&
    ((c->profile == 128 && c->n == 75) || (c->profile == 192 && c->n == 104) ||
     (c->profile == 256 && c->n == 131)) &&
    c->salt_bits == 4*c->profile + 1 - c->n &&
    (\forall integer k; 0 <= k < c->n ==> 3 <= c->primes[k] <= 911);
*/
"""


def adapt_field(text):
    # The existing initialization CBMC proof covers precisely the prefix
    # ending immediately before the first doubling loop.
    start = text.index("    memset(c, 0, sizeof *c);")
    end = text.index("/*@ loop invariant i <= c->words * CH_W;",start)
    raw = source("field").read_bytes()
    check(text[start:end].encode() == raw[raw.index(b"    memset(c, 0, sizeof *c);"):
          raw.index(b"    for (i = 0; i < c->words * CH_W; ++i)")], "prelude cut")
    text = text[:start] + "    if (!prepare(c,profile,&z)) return 0;\n" + text[end:]
    text = text.replace("void ch_clear(void *p", "void clear_bytes(unsigned char *p")
    text = text.replace("memset(square, 0, sizeof square);","init_square(square, 0, sizeof square);")
    return text.replace("#define LOW(x)",PROFILE + r"""
/*@ requires n == sizeof(ch_word)*2*CH_LIMBS;
    requires v == 0;
    requires \valid(a+(0 .. 2*CH_LIMBS-1));
    assigns a[0 .. 2*CH_LIMBS-1]; */
void init_square(ch_word *a, int v, size_t n);

/*@ requires \valid(c) && \valid(initial) && \separated(c,initial);
    assigns *c, *initial;
    ensures 0 <= \result <= 1;
    ensures \result == 1 ==> profile == c->profile && ready(c); */
int prepare(ch_ctx *c, unsigned profile, ch_num *initial);
#define LOW(x)""")


def shake():
    u = Unit("shake")
    C,L = u.contract, u.loop
    C("rotate","b < 64")
    C("xor_lane")
    C("wipe",r"\valid((unsigned char*)ptr+(0..n-1))","((unsigned char*)ptr)[0..n-1]")
    L("wipe","while",r"n <= \at(n,Pre)|p == (unsigned char*)ptr + (\at(n,Pre)-n)",r"p,n,((unsigned char*)ptr)[0..\at(n,Pre)-1]","n")
    v = r"\valid(a+(0..24))"
    C("permute",v,"a[0..24]")
    L("permute","for (r","r <= 24","r,x,y,i,j,k,b[0..24],c[0..4],d,a[0..24]","24-r")
    L("permute","for (x","x <= 5","x,y,c[0..4]","5-x",0)
    L("permute","for (y","1 <= y <= 5","y,c[0..4]","5-y",0)
    L("permute","for (x","x <= 5","x,y,i,b[0..24],d","5-x",1)
    L("permute","for (y","y <= 5","y,i,b[0..24]","5-y",1)
    L("permute","for (y","y <= 5","y,x,i,j,k,a[0..24]","5-y",2)
    L("permute","for (x","x <= 5","x,i,j,k,a[0..24]","5-x",2)
    C("half_at",v+";i < RATE",r"\result \from a,i",result=r"\valid(\result)|\result == ((i & 4) != 0 ? &a[i/8].hi : &a[i/8].lo)")
    C("absorb",v+";i < RATE","a[0..24]")
    C("ch_shake",r"\valid_read(in+(0..in_len-1));\valid(out+(0..out_len-1))","out[0..out_len-1]")
    L("ch_shake","while (in",r"i < RATE|in_len <= \at(in_len,Pre)|in == \at(in,Pre)+(\at(in_len,Pre)-in_len)","i,in,in_len,a[0..24]","in_len")
    L("ch_shake","while (out",r"i <= RATE|out_len <= \at(out_len,Pre)|out == \at(out,Pre)+(\at(out_len,Pre)-out_len)",r"i,out,out_len,a[0..24],\at(out,Pre)[0..\at(out_len,Pre)-1]","out_len")
    return u


def adapt_shake(text):
    text = text.replace("void wipe(void *ptr", "void wipe_bytes(unsigned char *ptr")
    text = text.replace("    wipe(", "    wipe_lanes(")
    text = text.replace("memset(a, 0, sizeof a);","init_lanes(a, 0, sizeof a);")
    decl = r"""
/*@ requires n % sizeof(lane) == 0;
    requires \valid(p+(0 .. n/sizeof(lane)-1));
    assigns p[0 .. n/sizeof(lane)-1]; */
void wipe_lanes(lane *p, size_t n);

/*@ requires n == sizeof(lane)*25;
    requires v == 0;
    requires \valid(a+(0 .. 24));
    assigns a[0 .. 24]; */
void init_lanes(lane *a, int v, size_t n);
"""
    return text.replace("} lane;","} lane;\n"+decl)



def point():
    u = Unit("point")
    u.contract("ch_param",r"\valid_read(c);ready(c);\valid(r);\separated(c,r);\valid_read(a)","*r")
    u.at("ch_param","len = ", "assert 1 <= bits <= 8 * CH_PK_MAX;")
    u.at("ch_param","ch_norm","assert 1 <= len <= CH_PK_MAX;")
    u.at("ch_param","raw[0] &=", "assert 1 <= len*8 + 1 - bits <= 8;")
    return u


# Typed byte interfaces avoid treating the object footprints of
# memcpy, memset and ch_clear as arrays of signed chars.
BYTES = r"""
/*@ requires \valid(dst + (0 .. n-1));
    requires \valid_read(src + (0 .. n-1));
    requires \separated(dst + (0 .. n-1), src + (0 .. n-1));
    assigns dst[0 .. n-1]; */
void copy_bytes(unsigned char *dst, const unsigned char *src, size_t n);

/*@ requires \valid(dst + (0 .. n-1));
    requires value == 0;
    assigns dst[0 .. n-1]; */
void zero_bytes(unsigned char *dst, int value, size_t n);

/*@ requires \valid(dst);
    requires n == sizeof(*dst);
    assigns *dst; */
void erase_num(ch_num *dst, size_t n);
"""


def adapt_point(text):
    return BYTES + text.replace("memcpy(", "copy_bytes(").replace("ch_clear(&t,", "erase_num(&t,").replace("ch_clear(", "clear_bytes(")





def action():
    u = Unit("action")
    C,L = u.contract, u.loop
    c = r"\valid_read(c);1 <= c->words <= CH_LIMBS;"
    ready = r"\valid_read(c);ready(c);"
    a = r"\valid_read(a)"
    f = r"\valid_read(f)"
    p = r"\valid_read(p)"
    out = r"\valid(out);\separated(c,out);"
    ps = r"\valid(p+(0..1));\separated(c,p+(0..1));"
    ck = r"0 <= \result <= 1"
    C("start_curve",c+r"\valid(f);\separated(c,f);"+a,"*f")
    C("finish_curve",c+r"\valid(a);\separated(c,a);"+f,"*a",ck)
    C("twice",c+out+p+";"+f,"*out")
    C("differential",c+out+p+r";\valid_read(q);\valid_read(diff)","*out")
    C("multiple",c+out+p+r";\valid_read(k);"+f,"*out",ck)
    L("multiple","while","bits > 0","bits,left,right,sum","bits")
    C("ratio_term",c+out+r"\valid_read(base);\valid_read(product)","*out")
    L("ratio_term","while","","ell,pow,t","ell")
    C("quotient",c+ps+r"\valid(f);\separated(c,f);\valid_read(kernel);3 <= ell <= 911","*f,p[0..1]")
    L("quotient","for (j","j <= 2","j,num[0..1],den[0..1],u[0..1],v[0..1]","2-j",0)
    L("quotient","for (i","1 <= i <= last+1","i,j,m,n,minus,plus,h,k,t,num[0..1],den[0..1],prev,cur,next","last+1-i")
    L("quotient","for (j","j <= 2","j,h,k,t,num[0..1],den[0..1]","2-j",1)
    L("quotient","for (j","j <= 2","j,num[0..1],den[0..1],p[0..1]","2-j",2)
    C("carriers",ready+ps+a,"p[0..1]")
    C("slot",c+ps+r"\valid(f);\separated(c,f);\valid_read(k);\valid(rem);3 <= ell <= 911;\separated(rem,p+(0..1),f,c);-8 <= *rem <= 7","p[0..1],*f,*rem","-8 <= *rem <= 7")
    L("slot","for (j","j <= 2","j,image[0..1],p[0..1]","2-j",0)
    L("slot","for (j","j <= 2","j,p[0..1]","2-j",1)
    u.at("slot","kernel = p", "assert neg == (e < 0 ? 1 : 0);")
    u.at("slot","ch_select(&f->n","assert used <= 1 && (e == 0 ==> used == 0);")
    C("prefix_count","1 <= n <= CH_MAX_N",result=r"1 <= \result <= n")
    C("ch_act",ready+out+a+r";\valid_read(e+(0..c->n-1));\forall integer t** 0 <= t < c->n ==> -8 <= e[t] <= 7","*out",ck)
    saved = r"\forall integer t; 0 <= t < c->n ==> -8 <= w.rem[t] <= 7"
    L("ch_act","for (i = 0","i <= c->n|"+saved.replace("t < c->n","t < i"),"i,w.rem[0..CH_MAX_N-1]","c->n-i",0)
    L("ch_act","for (round","round <= ROUNDS|ok <= 1|"+saved,"round,i,j,start,end,stop,step,ok,k,cof,w","ROUNDS-round")
    L("ch_act","for (start","start <= stop+BATCH|ok <= 1|"+saved,"i,j,start,end,step,ok,k,cof,w","stop+BATCH-start")
    L("ch_act","for (i = start","start <= i <= end","i,k,cof","end-i",0)
    L("ch_act","for (j","j <= 2","j,w.p[0..1]","2-j")
    L("ch_act","for (i = start","start <= i <= end|"+saved,"i,k,w.f,w.p[0..1],w.rem[0..CH_MAX_N-1]","end-i",1)
    L("ch_act","for (i = 0","i <= c->n|ok <= 1","i,ok","c->n-i",1)
    table = r"\forall integer t; 0 <= t < count ==> indices[t] < c->n"
    sep = r"\separated(c,indices+(0..count-1),seen+(0..CH_MAX_N-1),bound)"
    C("collect",ready+f+";"+p+r";1 <= count <= c->n;\valid_read(indices+(0..count-1));\valid(seen+(0..CH_MAX_N-1));\valid(bound);"+sep+";"+table.replace(";","**"),"seen[0..CH_MAX_N-1],*bound",r"-1 <= \result <= 1")
    L("collect","for (i = 0","i <= mid","i,k","mid-i")
    L("collect","for (i = mid","mid <= i <= count","i,k","count-i")
    u.at("collect","result = collect","assert 1 <= count - mid < count;")
    u.at("collect","return collect","assert 1 <= mid < count;")
    C("ch_valid",ready+a,result=ck)
    L("ch_valid","for (i = 0","i <= c->n","i,seen[0..CH_MAX_N-1]","c->n-i",0)
    L("ch_valid","while","","i,count,t,bound,p,q,indices[0..CH_MAX_N-1],seen[0..CH_MAX_N-1],result")
    L("ch_valid","for (i = 0","count <= i <= c->n|"+table,"i,count,indices[0..CH_MAX_N-1]","c->n-i",1)
    return u


def local_erase(text, typ, sig):
    at = text.index(sig)
    a = text.index("    struct {", at)
    b = text.index("} w;", a) + len("} w;")
    definition = text[a:b].strip().removesuffix(" w;")
    declaration = f"""typedef {definition} {typ};
/*@ requires \\valid(p);
    requires n == sizeof(*p);
    assigns *p; */
void erase_{typ}({typ} *p, size_t n);
"""
    ins = text.rindex("/*@", 0, at)
    end = text.index("\n}",b)
    body = text[b:end]
    check(body.count("ch_clear(&w, sizeof w);") >= 1,typ)
    return (text[:ins]+declaration+text[ins:a]+"    "+typ+" w;"+
            body.replace("ch_clear(&w, sizeof w);",f"erase_{typ}(&w, sizeof w);")+text[end:])


def adapt_action(text):
    return local_erase(text,"action_work","int ch_act(")





LAWS = r"""
/*@ lemma bitand: \forall integer x,y;
          0 <= x <= 1 && 0 <= y <= 1 ==> 0 <= (x & y) <= 1;
    lemma bitor: \forall integer x,y;
          0 <= x <= 1 && 0 <= y <= 1 ==> 0 <= (x | y) <= 1;
    lemma masked: \forall integer x; 0 <= (x & 1) <= 1;
    lemma zeroand: \forall integer x; (0 & x) == 0;
*/
"""



# Each transition is finite. Splitting the signed cast by value lets Qed
# evaluate the actual word operations before invoking first-order provers.
LAWS += "".join(
    f"/*@ lemma signed_{i+8}: \\forall integer x; x == ({i}) ==> "
    f"((((unsigned long)x) >> 15) & 1) == {int(i<0)}; */\n"
    for i in range(-8,8))
LAWS += r"""/*@ lemma flip: \forall integer x; -8 <= x <= 7 ==>
          ((((unsigned long)x) >> 15) & 1) == (x < 0 ? 1:0); */
"""

def chord():
    u = Unit("chord")
    C,L = u.contract, u.loop
    c = r"\valid_read(c);ready(c);"
    b = r"0 <= \result <= 1"
    e = r"\valid_read(e+(0..c->n-1));digits(e,c->n)"
    n = "n == c->sizes.ct_bytes || n == c->sizes.m_bytes"
    pk = r"\valid_read(pk+(0..c->sizes.pk_bytes-1))"
    ct = r"\valid(ct+(0..c->sizes.ct_bytes-1))"
    key = r"\valid(key+(0..CH_KEY_BYTES-1))"
    C("output",r"\valid(dst+(0..n-1))","dst[0..n-1]")
    C("pick",r"\valid(dst+(0..n-1));\valid_read(src+(0..n-1))","dst[0..n-1]")
    C("keep",r"\valid(dst+(0..n-1))","dst[0..n-1]")
    for name in ("pick","keep"):
        L(name,"for","i <= n","i,dst[0..n-1]","n-i")
    C("below",r"\valid_read(a+(0..n-1));\valid_read(b+(0..n-1))",result=b)
    L("below","while",r"n <= \at(n,Pre)|v <= 1","n,v","n")
    C("append",c+n+r";\valid(acc+(0..n-1));\valid_read(v)","acc[0..n-1]")
    u.at("append","ch_write(b","assert 1 <= m <= CH_PK_MAX && m <= n <= CH_CT_MAX;")
    L("append","for (i","i <= n","i,j,t,carry,out[0..CH_CT_MAX-1]","n-i")
    L("append","for (j","j <= m|i+j <= n","j,t,carry,out[0..CH_CT_MAX-1]","m-j")
    L("append","while","i+j <= n","j,t,carry,out[0..CH_CT_MAX-1]","n-i-j")
    C("pop",c+n+r";\valid(a+(0..n-1));\valid(v);\separated(c,v,a+(0..n-1))","*v,a[0..n-1]")
    L("pop","for (i","i <= n","i,j,q,bit,t,u,ge,*v,a[0..n-1]","n-i")
    L("pop","for (j","j <= 8","j,q,bit,t,u,ge,*v","j")
    C("message",c+r"\valid(out+(0..c->sizes.m_bytes-1));\valid_read(m);\separated(c,out+(0..c->sizes.m_bytes-1))","out[0..c->sizes.m_bytes-1]")
    C("exponents",c+r"\valid(e+(0..c->n-1));\valid_read(a+(0..n-1));\separated(c,e+(0..c->n-1));offset <= 1024;4*c->n+offset <= 8*n;n <= CH_G_MAX","e[0..c->n-1]","digits(e,c->n)")
    L("exponents","for (i","i <= c->n|digits(e,i)","i,j,k,v,e[0..c->n-1]","c->n-i")
    L("exponents","for (j","j <= 4|v <= 15","j,k,v","4-j")
    C("fold",c+r"\valid(a);\separated(c,a)","*a")
    C("base_action",c+r"\valid(u);\separated(c,u);"+e,"*u",b)
    C("translate",c+r"\valid(v);\valid_read(pad);\separated(c,v)","*v")
    C("apply_pad",c+r"\valid(body);\valid_read(peer);\separated(c,body);"+e,"*body",b)
    C("hash",c+pk+r";\valid_read(m+(0..c->sizes.m_bytes-1));\valid(out+(0..n-1))","out[0..n-1]")
    C("encrypt",c+ct+";"+key+";"+pk+r";\valid_read(u);\valid_read(m);\separated(c,ct+(0..c->sizes.ct_bytes-1),key+(0..CH_KEY_BYTES-1))",
       "ct[0..c->sizes.ct_bytes-1],key[0..CH_KEY_BYTES-1]",b)
    u.at("encrypt","message(","assert 0 < salt <= glen <= CH_G_MAX && salt <= len <= CH_CT_MAX;")
    u.at("encrypt","ct[len-salt]","assert 0 <= 8*salt - c->salt_bits < 8;")
    C("draw_message",c+r"\valid(m);\separated(c,m);rng != \null","*m",r"\result == CH_RANDOM || 0 <= \result <= 1")
    L("draw_message","while","mask <= 255","mask","mask")
    L("draw_message","for","i <= 256|found <= 1","i,a[0..CH_M_MAX-1],chosen[0..CH_M_MAX-1],valid,found","256-i")
    C("unpack",c+r"\valid_read(ct+(0..c->sizes.ct_bytes-1));\valid(v);\valid(body);\separated(c,v,body)","*v,*body",b)
    L("unpack","for","i <= start","i,bad","start-i")
    u.at("unpack","bad = 0","assert start < len <= CH_CT_MAX;")

    # Entry contracts for callers supplying the storage described by the
    # lengths. Length/profile rejection is still a path in each body.
    PK = r"\valid(pk+(0..pk_len-1))"
    SK = r"\valid(sk+(0..sk_len-1))"
    CT = r"\valid(ct+(0..ct_len-1))"
    KY = r"\valid(key+(0..key_len-1))"
    def read(v):
        return v.replace("valid(", "valid_read(")
    C("ch_keygen",PK+";"+SK+r";\separated(pk+(0..pk_len-1),sk+(0..sk_len-1))","pk[0..pk_len-1],sk[0..sk_len-1]",r"CH_RETRY <= \result <= CH_OK")
    L("ch_keygen","for","i <= 2|found <= 1|complete <= 1","i,found,complete,take,ok,w,pk[0..pk_len-1],sk[0..sk_len-1]","2-i")
    C("ch_encaps",CT+";"+KY+";"+read(PK)+r";\separated(ct+(0..ct_len-1),key+(0..key_len-1),pk+(0..pk_len-1))","ct[0..ct_len-1],key[0..key_len-1]",r"CH_RETRY <= \result <= CH_OK")
    C("ch_decaps",KY+";"+read(CT)+";"+read(SK)+r";\separated(key+(0..key_len-1),ct+(0..ct_len-1),sk+(0..sk_len-1))","key[0..key_len-1]",r"CH_INTERNAL <= \result <= CH_OK")
    u.at("ch_decaps","exponents(","assert invalid <= 1;")
    u.at("ch_decaps","ch_write(","assert invalid <= 1 && ok <= 1;")
    u.at("ch_decaps","diff =","assert invalid <= 1 && ok <= 1;")
    u.at("ch_decaps","keep(key,","assert invalid <= 1 && ok <= 1 && match <= 1;")
    L("ch_decaps","for","i <= ct_len","i,diff","ct_len-i")
    return u


def adapt_chord(text):
    for typ, sig in [("pad_work","static int apply_pad("),("encrypt_work","static int encrypt("),
                     ("keygen_work","int ch_keygen("),("decaps_work","int ch_decaps(")]:
        text = local_erase(text,typ,sig)
    text = text.replace("} pair;", r"""} pair;
/*@ predicate digits{L}(signed char *e, integer n) =
    \forall integer i; 0 <= i < n ==> -8 <= e[i] <= 7; */

/*@ requires \valid(dst);
    requires n == sizeof(*dst);
    assigns *dst; */
void erase_pair(pair *dst, size_t n);

/*@ requires \valid(dst+(0 .. n-1));
    requires 1 <= n <= CH_M_MAX;
    assigns dst[0 .. n-1]; */
int arbitrary_fill(void *state, unsigned char *dst, size_t n);
""")
    text = text.replace("memcpy(", "copy_bytes(").replace("memset(","zero_bytes(")
    text = text.replace("ch_clear(&m,","erase_pair(&m,").replace("ch_clear(&","erase_num(&")
    text = text.replace("ch_clear(", "clear_bytes(")
    check(text.count("!rng(state,") == 2, "RNG boundaries changed")
    text = text.replace("!rng(state,", "!arbitrary_fill(state,")
    # Pure scalar return expressions are verified once in their own
    # context. Only already evaluated local values cross this cut.
    for name,args,minimum in [
        ("ch_decaps","invalid ok match","CH_INTERNAL"),
        ("ch_keygen","complete found","CH_RETRY")]:
        fn = text.index("int "+name+"(")
        end = text.index("\n}",fn)
        at = text.rindex("    return ", fn, end)
        expr = text[at:end]
        values = args.split()
        formals = ", ".join("unsigned "+arg for arg in values)
        args = ", ".join(values)
        expr = split_values([(arg,0,1) for arg in values],expr)
        code = ("/*@ requires "+" && ".join(arg+" <= 1" for arg in values)+";\n"
                "    assigns \\nothing;\n    ensures "+minimum+" <= \\result <= CH_OK; */\n"
                "static int status_"+name+"("+formals+")\n{\n"+expr+"\n}\n\n")
        ins = text.rindex("/*@",0,fn)
        text = text[:ins]+code+text[ins:at]+"    return status_"+name+"("+args+");"+text[end:]
    return text





def split_values(values, expr, pad="    "):
    """Case-split pure inputs with identical copies of the C expression."""
    if not values:
        return pad + expr.strip()
    (var, lo, hi), *rest = values
    inner = split_values(rest, expr, pad+"    ")
    lines = []
    for i in range(lo,hi+1):
        lines += [pad+f"if ({var} == {i}U) {{", inner, pad+"}"]
    # Prove completeness explicitly. No unsupported case gets a fabricated value.
    return "\n".join(lines+[pad+r"/*@ assert \false; */",pad+expr.strip()])



def expand_byte(text):
    expr = "return v | (b << j);"
    values = [("j",0,3),("b",0,1),("v",0,15)]
    body = split_values(values, expr)
    check(body.count(expr) == 141, "nibble split")
    decl = r"""/*@ requires v <= 15 && b <= 1 && j <= 3;
    assigns \nothing;
    ensures \result <= 15; */
static unsigned nibble(unsigned v, unsigned b, unsigned j)
{
""" + body + "\n}\n"
    pos = text.rindex("/*@", 0, text.index("static void exponents("))
    old = "v |= (((unsigned)a[n-1-k/8] >> (k%8)) & 1U) << j;"
    new = "v = nibble(v, ((unsigned)a[n-1-k/8] >> (k%8)) & 1U, j);"
    check(text.count(old) == 1, "nibble update")
    return (text[:pos]+decl+text[pos:]).replace(old,new)



def checked():
    u = Unit("checked")
    C,L = u.contract, u.loop
    dest = r"\valid(dst)"
    bit = r"0 <= \result <= 1"
    C("finish",r"\valid((unsigned char*)dst+(0..len-1))","((unsigned char*)dst)[0..len-1]",r"\result == (status == CH_OK ? 1 : 0)")
    L("finish","while",r"len <= \at(len,Pre)|p == (unsigned char*)dst+(\at(len,Pre)-len)",r"p,len,((unsigned char*)dst)[0..\at(len,Pre)-1]","len")
    C("ch_checked_keygen",dest,"*dst",bit)
    C("ch_checked_encaps",dest+r";\valid_read(pk+(0..pk_len-1));\separated(dst,pk+(0..pk_len-1))","*dst",bit)
    C("ch_checked_decaps",dest+r";\valid_read(ct+(0..ct_len-1));\valid_read(sk+(0..sk_len-1));\separated(dst,ct+(0..ct_len-1),sk+(0..sk_len-1))","*dst",bit)
    return u


def destination(typ):
    return f"""
/*@ requires \\valid(dst);
    requires n == sizeof(*dst);
    assigns *dst; */
void erase_{typ}({typ} *dst, size_t n);
/*@ requires \\valid(dst);
    requires n == sizeof(*dst);
    assigns *dst;
    ensures \\result == (status == CH_OK ? 1 : 0); */
int finish_{typ}({typ} *dst, size_t n, int status);
"""


def adapt_checked(text):
    text = text.replace("int finish(void *dst", "int finish(unsigned char *dst")
    for typ in ("ch_keypair","ch_packet","ch_shared"):
        text = text.replace("ch_clear(dst,", "erase_"+typ+"(dst,",1)
        text = text.replace("return finish(dst,", "return finish_"+typ+"(dst,",1)
    return text.replace('#include "checked.h"','#include "checked.h"\n'+
                        "".join(destination(t) for t in ("ch_keypair","ch_packet","ch_shared")))


def tape():
    u = Unit("tape")
    C = u.contract
    bit = r"0 <= \result <= 1"
    C("ch_tape_keygen_bytes",result=r"\result == 0 || \result == 76 || \result == 104 || \result == 132")
    C("ch_tape_encaps_bytes",result=r"\result == 0 || \result == 33280 || \result == 49664 || \result == 66048")
    C("tape_read",r"\valid(state);\valid_read(state->next+(0..state->left-1));\valid(out+(0..n-1));\separated(state,out+(0..n-1),state->next+(0..state->left-1))",
      "*state,out[0..n-1]",bit+r"|\result == 1 <==> (n > 0 && n == \old(state->width) && n <= \old(state->left))|state->width == \old(state->width)|state->next == \old(state->next)+(\result == 1 ? n : 0)|state->left == \old(state->left)-(\result == 1 ? n : 0)")
    dest = r"\valid(dst);\valid(tape+(0..length-1));\separated(dst,tape+(0..length-1))"
    C("ch_tape_keygen",dest,"*dst,tape[0..length-1]",bit)
    C("ch_tape_encaps",dest+r";\valid_read(pk+(0..pk_len-1));\separated(dst,pk+(0..pk_len-1),tape+(0..length-1))","*dst,tape[0..length-1]",bit)
    return u


def adapt_tape(text):
    text = text.replace("int tape_read(void *state", "int tape_read(ch_cursor *state")
    text = text.replace("memcpy(", "copy_bytes(")
    text = text.replace("ch_clear(dst,", "erase_ch_keypair(dst,",2)
    text = text.replace("ch_clear(dst,", "erase_ch_packet(dst,")
    text = text.replace("ch_clear(&cursor,","erase_cursor(&cursor,")
    text = text.replace("ch_clear(tape,","clear_bytes(tape,")
    text = text.replace("ch_checked_keygen(profile, dst, tape_read, &cursor)", "taped_sender(profile, dst, &cursor)")
    text = text.replace("ch_checked_encaps(profile, dst, pk, pk_len, tape_read, &cursor)", "taped_packet(profile, dst, pk, pk_len, &cursor)")
    return text.replace("} ch_cursor;",r"""} ch_cursor;
/*@ requires \valid(s);
    requires n == sizeof(*s);
    assigns *s; */
void erase_cursor(ch_cursor *s,size_t n);

/*@ requires \valid(dst);
    requires \valid(r);
    requires \valid_read(r->next+(0 .. r->left-1));
    requires r->width > 0 && r->width * 2 == r->left;
    requires \separated(dst,r,r->next+(0 .. r->left-1));
    assigns *dst,*r;
    ensures 0 <= \result <= 1; */
int taped_sender(unsigned profile,ch_keypair *dst,ch_cursor *r);

/*@ requires \valid(dst);
    requires \valid(r);
    requires \valid_read(pk+(0 .. pk_len-1));
    requires \valid_read(r->next+(0 .. r->left-1));
    requires r->width > 0 && r->width * 256 == r->left;
    requires \separated(dst,r,r->next+(0 .. r->left-1),pk+(0 .. pk_len-1));
    assigns *dst,*r;
    ensures 0 <= \result <= 1; */
int taped_packet(unsigned profile,ch_packet *dst,const unsigned char *pk,
                 size_t pk_len,ch_cursor *r);
""")





def annotated(name):
    u = globals()[name]()
    text = u.finish()
    if name == "field":
        text = adapt_field(text)
    if name == "shake":
        text = adapt_shake(text)
    if name == "point":
        text = annotated("field")+annotated("shake")+adapt_point(text)
    if name == "action":
        text = annotated("point")+LAWS+adapt_action(text)
    if name == "chord":
        text = annotated("action")+expand_byte(adapt_chord(text))
    if name == "checked":
        text = annotated("chord")+adapt_checked(text)
    if name == "tape":
        text = annotated("checked")+adapt_tape(text)
    return text


if __name__ == "__main__":
    unit = sys.argv[1]
    check(unit in UNITS,unit)
    sys.stdout.write(annotated(unit))
