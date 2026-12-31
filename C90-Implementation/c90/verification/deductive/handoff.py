"""Reissue the concrete initialization prefix against the WP entry predicate.

For an unsupported unsigned profile the code must return 0. For a supported
profile it must establish every part of ready, with the original call order.
"""
from pathlib import Path
import argparse
import hashlib
import os
import re
import subprocess
import sys
import tempfile
HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import add

MODES = {"LP64": ["--arch","x86_64","--LP64"],
         "LP64-small": ["--arch","x86_64","--LP64","-DCH_SMALL"],
         "ILP32": ["--arch","i386","--ILP32"]}
PROFILES = (128,192,256,0)
CBMC = os.getenv("CBMC","cbmc")

def need(ok,key):
    if not ok:
        raise ValueError(key)

def sha(b):
    return hashlib.sha256(b).hexdigest()

def generate():
    data = add.source("field").read_text()
    low = re.findall(r"^#define LOW\(x\).*",data,re.M)
    need(len(low)==1,"word mask")
    first = data.index("    unsigned top, last, i, j;")
    last = data.index("    for (i = 0; i < c->words * CH_W; ++i)",first)
    fragment = data[first:last]
    whole = add.annotated("field")
    need(add.PROFILE in whole and whole.count("if (!prepare(c,profile,&z)) return 0;")==1,"WP split")
    declared = r"""/*@ requires \valid(c) && \valid(initial) && \separated(c,initial);
    assigns *c, *initial;
    ensures 0 <= \result <= 1;
    ensures \result == 1 ==> profile == c->profile && ready(c); */
int prepare(ch_ctx *c, unsigned profile, ch_num *initial);"""
    need(whole.count(declared)==whole.count("int prepare(")==1,"complete prepare contract")
    # Translate the two chained comparisons and one bounded universal.
    # All evaluated sizing expressions fit in unsigned on these ABIs.
    sizes,ready = add.PROFILE.split("predicate ready{L}(ch_ctx *c) =")
    sizes = sizes.split("predicate good_sizes{L}(integer p, ch_sizes *s) =")[1].strip()
    need(sizes.endswith(";") and ready.endswith(";\n*/\n"),"predicate syntax")
    ready = ready.removesuffix(";\n*/\n")
    quant = r"(\forall integer k; 0 <= k < c->n ==> 3 <= c->primes[k] <= 911)"
    need(ready.endswith(quant) and ready.count("1 <= c->words <= CH_LIMBS")==1,"ready syntax")
    ready = ready.removesuffix(quant)+"small_factors(c)"
    ready = ready.replace("1 <= c->words <= CH_LIMBS","1 <= c->words && c->words <= CH_LIMBS")
    return '''#include <assert.h>
#include "field.c"
''' + low[0] + '''
static int prepare(ch_ctx *c, unsigned profile, ch_num *initial)
{
''' + fragment + '''    *initial = z;
    return 1;
}

static int good_sizes(unsigned p, const ch_sizes *s)
{
    return ''' + sizes + '''
}

static int small_factors(const ch_ctx *c)
{
    unsigned k;
    for (k = 0; k < c->n; ++k)
        if (c->primes[k] < 3 || c->primes[k] > 911) return 0;
    return 1;
}

static int ready(const ch_ctx *c)
{
    return ''' + ready + ''';
}

extern unsigned nondet_profile(void);
void handoff(void)
{
    ch_ctx c;
    ch_num z;
    unsigned p, i;
    int success;
#if PROFILE
    p = PROFILE;
#else
    p = nondet_profile();
    __CPROVER_assume(p != 128 && p != 192 && p != 256);
#endif
    success = prepare(&c,p,&z);
    assert(success == (PROFILE != 0));
    if (success) {
        assert(c.profile == p);
        assert(ready(&c));
        for (i = 0; i < CH_LIMBS; ++i)
            assert(z.v[i] == (i == 0 ? 1U : 0U));
    }
}
'''

def header(text):
    return [f"{sha(f.read_bytes())}  ../../{f.name}" for f in
           [add.ROOT/x for x in ("field.c","internal.h","chord.h")]] + [
            "acsl "+sha(add.PROFILE.encode()), "harness "+sha(text.encode())]

def run(d,mode,p,negative=False):
    flags = MODES[mode].copy()
    if mode=="ILP32" and os.environ.get("I386_HEADERS"):
        flags += ["-I"+os.environ["I386_HEADERS"],"-I/usr/include/x86_64-linux-gnu"]
    cmd = [CBMC,*flags,"--c89","-DPROFILE="+str(p),"--function","handoff","--unwind","372" if p else "2",
           "--unwinding-assertions","--bounds-check","--pointer-check","--pointer-overflow-check",
           "--signed-overflow-check","--div-by-zero-check","--undefined-shift-check",
           "--drop-unused-functions","--slice-formula","entry.c"]
    proc = subprocess.run(cmd,cwd=d,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    data = proc.stdout
    if negative:
        need(proc.returncode==10 and "VERIFICATION FAILED" in data and
             re.search(r"assertion ready\(&c\): FAILURE",data),data[-1500:])
        return "Invalid factor count rejected."
    match = re.search(r"^\*\* 0 of (\d+) failed \(1 iterations\)$",data,re.M)
    need(proc.returncode==0 and match and "VERIFICATION SUCCESSFUL" in data,data[-1500:])
    properties = [s for s in data.splitlines() if s.endswith(": SUCCESS")]
    expected = ["success == (PROFILE != 0)", "c.profile == p", "ready(&c)",
                "z.v[i] == (i == 0 ? 1U : 0U)"]
    found = re.findall(r"^\[handoff\.assertion\.(\d+)\] line \d+ assertion (.+): SUCCESS$",data,re.M)
    need(found==[(str(i+1),v) for i,v in enumerate(expected)],found)
    need(len(properties)==int(match[1]),data[-1400:])
    return f"{mode} {p or 'other'} {match[1]} "+sha("\n".join(properties).encode())

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory",action="store_true")
    parser.add_argument("--emit",action="store_true")
    args = parser.parse_args()
    text = generate()
    top = header(text)
    file = HERE/"HANDOFF.txt"
    if args.inventory:
        rows = file.read_text().splitlines()
        need(rows[:5]==top and rows[-1]=="Invalid factor count rejected.",file)
        pairs = [(m,str(p or "other")) for m in MODES for p in PROFILES]
        need(len(rows)==len(pairs)+6,file)
        total = 0
        for line,(mode,p) in zip(rows[5:-1],pairs,strict=True):
            need(re.fullmatch(f"{mode} {p} [1-9]"+r"\d* [0-9a-f]{64}",line),line)
            total += int(line.split()[2])
        print(f"{len(pairs)} CBMC initialization handoffs, {total} property instances")
        return
    need(subprocess.check_output([CBMC,"--version"],text=True).startswith("6.11.0"),"CBMC version")
    with tempfile.TemporaryDirectory() as work:
        d = Path(work)
        for f in ("field.c","internal.h","chord.h"):
            (d/f).write_bytes((add.ROOT/f).read_bytes())
        (d/"entry.c").write_text(text)
        rows = top.copy()
        for row in top:
            print(row,flush=True)
        for mode in MODES:
            for p in PROFILES:
                row = run(d,mode,p)
                print(row,flush=True)
                rows.append(row)
        need(text.count("c->n == 75")==1,"control site")
        (d/"entry.c").write_text(text.replace("c->n == 75","c->n == 74"))
        rows.append(run(d,"LP64",128,True))
        print(rows[-1],flush=True)
    if not args.emit:
        need(rows==file.read_text().splitlines(),file)

if __name__=="__main__":
    main()
