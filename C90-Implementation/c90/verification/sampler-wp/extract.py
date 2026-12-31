"""Inject ACSL at unique sites. Retain every C statement, including both loops."""
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
SOURCE = (HERE / "../../chord.c").read_bytes().decode("ascii")
PRELUDE = (HERE / "contracts.acsl").read_text(encoding="ascii")


def function(name):
    starts = list(re.finditer(r"^static (?:unsigned|int|void) " + name + r"\(", SOURCE, re.M))
    if len(starts) != 1:
        raise ValueError(f"{name} definition not unique")
    pos = starts[0].start()
    raw = SOURCE[pos:SOURCE.index("\n}\n", pos)+3]
    if raw.count("{") != raw.count("}") or "/*@" in raw:
        raise ValueError(f"unrecognized {name} body")
    return raw


def annotate(name, inserts):
    raw = function(name)
    code = raw
    for anchor, note in inserts:
        if code.count(anchor) != 1 or re.sub(r"/\*@.*?\*/", "", note, flags=re.S).strip():
            raise ValueError(f"invalid insertion before {anchor!r}")
        code = code.replace(anchor, note+anchor)
    # Strip exactly the material inserted, including adjacent whitespace.
    stripped = code
    for anchor, note in reversed(inserts):
        if stripped.count(note+anchor) != 1:
            raise ValueError(f"ambiguous reversal at {anchor!r}")
        stripped = stripped.replace(note+anchor, anchor)
    if stripped != raw:
        raise ValueError(f"{name} failed byte-level roundtrip")
    return code


def sampler():
    return PRELUDE + annotate("draw_message", [
        ("    while (", r"""    /*@ loop invariant masks: ones(mask);
        loop invariant mask >= bound[0];
        loop assigns mask;
        loop variant mask; */
"""),
        ("    memset(chosen", r"""    /*@ assert mask == upper(cap(0)); */
    /*@ ghost first=256; */
"""),
        ("    found = 0;", r"""    /*@ assert empty: \forall integer j; 0<=j<n ==> chosen[j]==0; */
    /*@ assert pinned: \forall integer j; 0<=j<n ==> bound[j]==cap(j); */
    /*@ assert top: 0<=mask<=255; */
"""),
        ("    for (i =", r"""    /*@ loop invariant 0 <= i <= 256;
        loop invariant cursor == i;
        loop invariant \forall integer k; 0<=k<i ==> okay(k);
        loop invariant first == 256 || first < i;
        loop invariant found == (first == 256 ? 0 : 1);
        loop invariant rejected: \forall integer k; 0<=k<i && k<first ==> !eligible(k,n);
        loop invariant first < i ==> eligible(first,n);
        loop invariant chosen_bytes: held(&chosen[0],n,first);
        loop assigns i, cursor, valid, first, found, chosen[0..n-1], a[0..n-1];
        loop variant 256-i; */
"""),
        ("        if (!rng", "        /*@ calls provider; */\n"),
        ("            return CH_RANDOM;", r"""            /*@ assert failure_wipe: \forall integer j; 0<=j< CH_M_MAX ==> a[j]==0 && chosen[j]==0; */
"""),
        ("    return (int)found;", r"""    /*@ assert success_wipe: \forall integer j; 0<=j< CH_M_MAX ==> a[j]==0 && chosen[j]==0; */
"""),
        ("        a[0] &=", r"""        /*@ assert returned: okay(i); */
        /*@ assert responses: \forall integer k; 0<=k<=i ==> okay(k); */
        /*@ assert raw_bytes: \forall integer j; 0<=j<n ==> a[j] == unit(i,j); */
"""),
        ("        valid = below", r"""        /*@ assert high: a[0] == candidate(i,0); */
        /*@ assert masked: \forall integer j; 0<=j<n ==> a[j] == candidate(i,j); */
        /*@ assert stable: \forall integer j; 0<=j<n ==> bound[j] == cap(j); */
"""),
        ("        pick(", r"""        /*@ assert snapshot: consistent(&a[0],&bound[0],i,n); */
        /*@ assert equivalence: LT(&a[0],&bound[0],0,n) <==> eligible(i,n); */
        /*@ assert cmp: valid == 1 <==> eligible(i,n); */
        /*@ assert gate_00: valid==0 && found==0 ==> (valid & (1-found)) == 0; */
        /*@ assert gate_01: valid==0 && found==1 ==> (valid & (1-found)) == 0; */
        /*@ assert gate_10: valid==1 && found==0 ==> (valid & (1-found)) == 1; */
        /*@ assert gate_11: valid==1 && found==1 ==> (valid & (1-found)) == 0; */
        /*@ assert bitwise: (valid & (1-found)) == (valid==1 && found==0 ? 1:0); */
        /*@ assert until: valid==0 ==> (\forall integer k; 0<=k<=i && k<first ==> !eligible(k,n)); */
"""),
        ("        found |=", r"""        /*@ assert copied: valid==1 && found==0 ==>
              held(&chosen[0],n,i); */
        /*@ assert skipped: (valid==0 || found==1) ==>
              held(&chosen[0],n,first); */
        /*@ ghost if (valid & (1U-found)) first=i; */
        /*@ assert retained: held(&chosen[0],n,first); */
"""),
        ("    pop(c,", r"""    /*@ assert exposed: \forall integer j; 0<=j<n ==>
                  chosen[j] == (first == 256 ? 0 : candidate(first,j)); */
"""),
    ])


def shared_contract(name):
    # The sampler and its independently checked callees use the very same
    # prototypes and postconditions, with extra scalar laws only at the leaves.
    signature = function(name).split("\n{", 1)[0] + ";"
    if PRELUDE.count(signature) != 1:
        raise ValueError(f"contract for {name} does not match the library")
    end = PRELUDE.index(signature)
    return PRELUDE[PRELUDE.rindex("/*@", 0, end):end]


def mask(name, safety):
    pick = name == "pick"
    contract = shared_contract("pick") if pick else r"""/*@ requires 0 < n <= CH_CT_MAX;
    requires bit == 0 || bit == 1;
    requires \valid(dst + (0..n-1));
    assigns dst[0..n-1];
    ensures \forall integer j; 0 <= j < n ==>
        dst[j] == (bit == 1 ? \old(dst[j]) : 0); */
"""
    if safety:
        # Permit arbitrary volatile observations. Retain the frame, variant
        # and memory checks, which need no scalar mask hypothesis.
        contract = contract[:contract.index("    ensures")] + "*/\n"
        return contract + annotate(name, [("    for (", r"""    /*@ loop invariant 0 <= i <= n;
        loop assigns i,dst[0..n-1];
        loop variant n-i; */
""")])

    leaf = r"""requires \forall integer j; 0<=j<n ==>
      (unsigned char)(dst[j] ^ (unsigned char)(((unsigned long)(dst[j]^src[j])) & (unsigned long)(-(bit&1)))) == (bit == 1 ? src[j] : dst[j]);""" if pick else r"""requires \forall integer j; 0<=j<n ==>
      (unsigned char)(dst[j] & (unsigned char)((unsigned long)(-(bit&1)))) == (bit == 1 ? dst[j] : 0);"""
    contract = contract.replace("/*@ ", "/*@ " + leaf + "\n    ", 1)
    loop = r"""    /*@ assert bit == 0 ==> mask == 0; */
    /*@ assert bit == 1 ==> mask == ULONG_MAX; */
    /*@ loop invariant 0 <= i <= n;
        loop invariant \forall integer j; 0 <= j < i ==>
            dst[j] == (bit == 1 ? src[j] : \at(dst[j],Pre));
        loop invariant \forall integer j; i <= j < n ==> dst[j] == \at(dst[j],Pre);
        loop assigns i,dst[0..n-1];
        loop variant n-i; */
"""
    if pick:
        write = ("        dst[i] ^=", r"""        /*@ assert ((unsigned char)(dst[i] ^ (unsigned char)(((unsigned long)(dst[i]^src[i])) & mask))) == (bit == 1 ? src[i] : dst[i]); */
""")
    else:
        loop = loop.replace(r"src[j] : \at(dst[j],Pre)", r"\at(dst[j],Pre) : 0")
        write = ("dst[i] &=", "/*@ assert ((unsigned char)(dst[i] & (unsigned char)mask)) == (bit == 1 ? dst[i] : 0); */ ")
    return contract + annotate(name, [("    for (", loop), write])


def below():
    law = r"""/*@ predicate BorrowLaw =
   (\forall unsigned char x,y; \forall unsigned b;
      b == 0 || b == 1 ==>
      ((((unsigned)((unsigned)(x-y)-b)) >> 8) & 1) == (x < y+b ? 1:0));
*/
"""
    spec = shared_contract("below").replace("/*@ ", "/*@ requires BorrowLaw;\n    ", 1)
    return law + spec + annotate("below", [
        ("    while (", r"""    /*@ loop invariant 0<=n<=\at(n,Pre);
        loop invariant v == 0 || v == 1;
        loop invariant v == 1 <==> LT(a,b,n,\at(n,Pre));
        loop assigns n,v;
        loop variant n; */
"""),
        ("        v = (((unsigned)", r"""        /*@ assert n+1 == \at(n,LoopCurrent); */
        /*@ assert v == 1 <==> LT(a,b,n+1,\at(n,Pre)); */
        /*@ assert less_head: smaller(a,b,n,n) <==> (a[n] < b[n]); */
        /*@ assert less_more: \forall integer k; n<k<\at(n,Pre) ==>
                (smaller(a,b,n,k) <==> (a[n] == b[n] && smaller(a,b,n+1,k))); */
        /*@ assert less: a[n] < b[n] ==> LT(a,b,n,\at(n,Pre)); */
        /*@ assert greater: a[n] > b[n] ==> !LT(a,b,n,\at(n,Pre)); */
        /*@ assert same: a[n] == b[n] ==> (LT(a,b,n,\at(n,Pre)) <==> LT(a,b,n+1,\at(n,Pre))); */
        /*@ assert LT(a,b,n,\at(n,Pre)) <==> (a[n] < b[n] + v); */
        /*@ assert ((((unsigned)((unsigned)(a[n]-b[n])-v)) >> 8) & 1) ==
              (a[n] < b[n] + v ? 1 : 0); */
"""),
    ])


def initialization():
    code = (HERE / "initialization.acsl").read_text(encoding="ascii")
    for name in ("pick", "keep"):
        body = annotate(name, [("    for (", r"""    /*@ loop invariant 0 <= i <= n;
        loop invariant \initialized(&i);
        loop invariant \initialized(dst+(0..n-1));
        loop assigns i,dst[0..n-1];
        loop variant n-i; */
""")])
        code = code.replace("@@"+name+"@@", body.rstrip())
    body = annotate("below", [("    while (", r"""    /*@ loop invariant 0<=n<=\at(n,LoopEntry);
        loop invariant v==0 || v==1;
        loop invariant \initialized(&v);
        loop assigns n,v;
        loop variant n; */
""")])
    code = code.replace("@@below@@", body.rstrip())
    body = annotate("draw_message", [
        ("    while (", r"""    /*@ loop invariant \initialized(&mask);
        loop assigns mask;
        loop variant mask; */
"""),
        ("    for (", r"""    /*@ loop invariant 0<=i<=256;
        loop invariant found==0 || found==1;
        loop invariant \initialized(&i) && \initialized(&found);
        loop invariant \initialized(chosen+(0..n-1));
        loop assigns i,valid,found,chosen[0..n-1],a[0..n-1];
        loop variant 256-i; */
"""),
        ("        if (!rng", "        /*@ calls provider; */\n"),
    ])
    code = code.replace("@@draw_message@@", body.rstrip())
    if "@@" in code:
        raise ValueError("unfilled initialization contract")
    return code


def generate(out):
    typedef = re.findall(r"^typedef struct .*? pair;$", SOURCE, re.M)
    if len(typedef) != 1 or PRELUDE.count(typedef[0]) != 1:
        raise ValueError("pair type mismatch")
    inc = '#include "internal.h"\n'
    lt = PRELUDE[PRELUDE.index("/*@ predicate smaller"):PRELUDE.index("/*@ requires")]
    outputs = {
        "sampler.c": sampler(),
        "init.c": initialization(),
        "selection.c": inc + lt + mask("pick", False) + mask("keep", False) + below(),
        "volatile.c": inc + mask("pick", True) + mask("keep", True),
        "selected.inc": "".join(function(n) for n in ("pick","keep","below","exponents")),
    }
    for name, body in outputs.items():
        (out/name).write_bytes(body.encode("ascii"))


if __name__ == "__main__":
    generate(Path(sys.argv[1]))
