"""Initialization supplement for the C90 point and curve programs."""
from pathlib import Path
import sys
import re
sys.path.insert(0,str(Path(__file__).resolve().parent))
import add
from defined import defined, num, limb, field

def initialized(items):
    return [defined("&"+x) for x in items.split()]

def numbers(items):
    return [limb(x+".v") for x in items.split()]

def point(items):
    return [limb(f"{x}.{z}.v") for x in items.split() for z in ("x","z")]

def curve(x):
    return numbers(x+".n "+x+".d")

def contract(u,name,pre=(),post=()):
    at=u.spans[name][0]
    note=u.notes[at]
    req="".join("requires "+s+";\n    " for s in pre)
    out="".join("    ensures "+s+";\n" for s in post)
    u.notes[at]=note.replace("/*@ ","/*@ "+req).replace(" */","\n"+out+" */")

def loops(u,name,*inv):
    start,end=u.spans[name]
    sites=sorted(k for k in u.notes if start<k<end and "loop assigns" in u.notes[k])
    add.check(len(sites)==len(inv),name)
    for k,(scalars,conds) in zip(sites,inv):
        txt="".join("loop invariant "+x+";\n    " for x in initialized(scalars)+conds)
        u.notes[k]=u.notes[k].replace("loop assigns",txt+"loop assigns")

def plain(text):
    return re.sub(r"/\*@.*?\*/\n","",text,flags=re.S)

def operand(x):
    return x[1:] if x.startswith("*") and "." not in x else "&"+x

def copies(code):
    before=code
    rules=[]
    # Only use initialized_copy on disjoint source/destination objects.
    def step(lhs,rhs,attrs):
        def item(x,z):
            return operand(x) if not z else (x[1:]+"->"+z if x.startswith("*") else x+"."+z)
        def address(x,z):
            return ("&" if z else "")+item(x,z)
        return " ".join(f"initialized_copy({address(lhs,z)},{address(rhs,z)});" for z in attrs)
    def replace(name,lhs,rhs,attrs=("",)):
        nonlocal code
        key=lhs+" = "+rhs+";"
        expr=step(lhs,rhs,attrs)
        key="    "+key
        expr="    "+expr
        add.check(code.count(key)==1 and expr not in code,name+" "+key)
        rules.append((key,expr))
        code=code.replace(key,expr)
    for dst,src in (("f->d","c->one"),("sum.x","c->one"),("pow","*base"),("*out","t"),
                    ("p[0].x","*a"),("p[1].z","p[0].z")):
        replace("number",dst,src)
    for dst,src in (("left","*p"),("sum","*p"),("left","sum"),("right","sum"),("*out","left"),
                    ("tmp","p[0]")):
        replace("point",dst,src,("x","z"))
    restored=code
    for key,expr in reversed(rules):
        restored=restored.replace(expr,key)
    add.check(restored==before and len(rules)==12,"copy projections")
    return code

def source():
    u=add.action()
    C=lambda *args:contract(u,*args)
    ctx=initialized("c->words c->factor")+numbers("c->p c->one c->two c->half")
    ext=ctx+initialized("c->n c->profile")+numbers("c->order c->rr")+[limb("c->primes","c->n")]
    f=curve("(*f)")
    a=[num("a")]
    p=point("(*p)")
    pair=point("p[0] p[1]")
    out=point("(*out)")
    C("start_curve",ctx+a,f)
    C("finish_curve",ctx+f,a)
    C("twice",ctx+p+f+[r"\separated(f,out)"],out)
    C("differential",ctx+p+point("(*q) (*diff)")+[r"\separated(out,diff)"],out)
    C("multiple",ctx+p+f+[num("k"),r"\separated(f,out)"],
        [r"(\result == 1 || out == p) ==> "+s for s in out])
    loops(u,"multiple",("bits",point("left right")))
    C("ratio_term",ctx+[num("base"),num("product")],[num("out")])
    loops(u,"ratio_term",("ell",numbers("pow t")))
    C("carriers",ext+a+[r"\separated(a,p+(0..1))"],pair)
    u.at("ratio_term","ell >>=", "assert 0 < ell && (ell >> 1) < ell;")
    t=add.adapt_action(u.finish())
    add.check(plain(t)==plain(add.adapt_action(add.action().finish())),"action statements")
    param=add.point()
    contract(param,"ch_param",ext+a,[num("r")])
    for old,new in (("ok = ch_inv(c, &t, &f->d);","ok = (ch_inv(c, &t, &f->d) == 1);"),
                   ("bits = ch_bits(k);","bits = ch_bits(k) | 0U;"),
                   ("base = (unsigned)ch_zero(a);","base = (unsigned)(ch_zero(a) == 1);")):
        add.check(t.count(old)==1,old)
        t=t.replace(old,new)
    # Each replacement acts on a scalar whose range is already in its
    # callee's postcondition. The original C expressions are present in
    # the base proof. These identities preserve unsigned values or bits.
    return field()+add.annotated("shake")+add.adapt_point(param.finish())+add.LAWS+copies(t)
