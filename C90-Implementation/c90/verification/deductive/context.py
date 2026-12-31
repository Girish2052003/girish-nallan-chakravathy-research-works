"""Frama-C Eva. Check the bridge, full C initializer and public tape sizes.

The ordinary-memory run additionally compares every limb of the prepared
constants against the integers in the machine-checked Lean schedules.
"""
from pathlib import Path
import argparse
import os
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import handoff
from handoff import need, sha
import add

SCHEDULES = HERE.parent/"limbs"/"Schedules.lean"
MODELS = {
    # machine, extra flag, limb bits, integer bits, size_t bits
    "lp64": ("x86_64", "-UCH_SMALL", 32, 32, 64),
    "short": ("x86_64", "-DCH_SMALL", 16, 32, 64),
    "ilp32": ("x86_32", "-UCH_SMALL", 16, 32, 32),
    "int16": ("x86_16", "-UCH_SMALL", 16, 16, 16),
}
PROFILES = {128:(76,33280),192:(104,49664),256:(132,66048)}
EVA = os.environ.get("FRAMAC_CONTEXT", os.environ.get("FRAMAC","frama-c"))

def lines(profile,bits,ordinary):
    """Emit a separate assertion for each word, including padding limbs."""
    name = f"{profile}_{bits}"
    captures = re.findall(
        rf"^theorem profile{name} : Profile \(2\^{bits}\) (\d+) (\d+) (\d+)\n"
        r" (0x[\da-fA-F]+)\n (0x[\da-fA-F]+)\n (0x[\da-fA-F]+)\n"
        rf" inverse{name} symbol{name} := by$",SCHEDULES.read_text(),re.M)
    need(len(captures)==1,name)
    words,cap,f,p,one,rr = (int(s,0) for s in captures[0])
    need(cap==(1030+bits-1)//bits and 1<=words<=cap and f<2**bits,name)
    need((f*p+1)%2**bits==0 and one==2**(bits*words)%p and rr==one**2%p,name)
    values = {"p":p,"order":p+1,"half":(p+1)//2}
    if ordinary:
        values.update(one=one,two=(2*one)%p,rr=rr)
    yield f"c.words == {words}"
    yield f"c.factor == {f}"
    for field,v in values.items():
        for i in range(cap):
            yield f"c.{field}.v[{i}] == {v%(2**bits)}"
            v //= 2**bits
        need(v==0,(field,v))

def source(model,profile,ordinary):
    _,_,bits,intbits,sizebits = MODELS[model]
    expected_sk,expected_ct = PROFILES.get(profile,(0,0))
    if expected_ct >= 2**sizebits:
        expected_ct = 0
    prefix = handoff.generate().split("extern unsigned nondet_profile(void);")[0]
    prefix = prefix.replace("#include <assert.h>","#include <limits.h>")
    tape = add.source("tape").read_text()
    prefix += '#include "tape.h"\n'
    prefix += tape[tape.index("size_t ch_tape_keygen_bytes"):tape.index("static int tape_read")]
    text = prefix + r"""
unsigned p;
int completion;
volatile unsigned profile;
int main(void)
{
    ch_ctx c;
    ch_num z;
    unsigned i;
    int success, ok;
    size_t sk, ct;
"""
    def assertion(expr):
        return "    /*@ assert "+expr+"; */\n"
    text += assertion(f"sizeof(unsigned)*CHAR_BIT == {intbits}")
    text += assertion(f"sizeof(size_t)*CHAR_BIT == {sizebits}")
    text += assertion(f"CH_W == {bits}")
    if profile:
        text += f"    p = {profile};\n"
    else:
        # Keep four separate intervals for the complement. The early return
        # excludes just the three values with dedicated successful runs.
        text += """    p = profile;
    if (p < 128) {}
    else if (p > 128 && p < 192) {}
    else if (p > 192 && p < 256) {}
    else if (p <= 256) return 0;
"""
    if not ordinary:
        text += "    success = prepare(&c,p,&z);\n"
        text += assertion(f"success == {int(bool(profile))}")
        if profile:
            text += r"""    /*@ assert c.profile == p; */
    ok = ready(&c);
    /*@ assert ok == 1; */
    /*@ assert \initialized(&c); */
    /*@ assert \initialized(&z); */
    /*@ assert z.v[0] == 1; */
    for (i=1; i<CH_LIMBS; ++i) {
        /*@ assert z.v[i] == 0; */
    }
"""
    text += """    success = ch_init(&c,p);
    sk = ch_tape_keygen_bytes(p);
    ct = ch_tape_encaps_bytes(p);
"""
    text += assertion(f"success == {int(bool(profile))}")
    text += assertion(f"sk == {expected_sk}")
    text += assertion(f"ct == {expected_ct}")
    if profile:
        text += r"""    /*@ assert c.profile == p; */
    ok = ready(&c);
    /*@ assert ok == 1; */
    /*@ assert \initialized(&c); */
"""
        text += "".join(assertion(expr) for expr in lines(profile,bits,ordinary))
    text += "    completion = 1;\n    return 0;\n}\n"
    return text

def field(ordinary):
    orig = add.source("field").read_text()
    marker = "    volatile unsigned long opaque;"
    need(orig.count(marker)==1,marker)
    return orig.replace(marker,"    unsigned long opaque;") if ordinary else orig

def solve(root,model,p,ordinary,src,body,mutate=False):
    root.mkdir(parents=True,exist_ok=False)
    if mutate:
        need(src.count("assert ct == 33280;")==1,src[-600:])
        src = src.replace("assert ct == 33280;","assert ct == 33281;")
    (root/"field.c").write_text(body)
    (root/"entry.c").write_text(src)
    arch,flag = MODELS[model][:2]
    opts = ["-machdep",arch,"-eva","-eva-slevel","200000","-eva-precision","1",
            "-eva-no-show-progress","-cpp-extra-args="+flag+" "+" ".join(
                "-I"+str(add.ROOT/x) for x in ("","checked","tape")),"entry.c"]
    proc = subprocess.run([EVA,*opts],cwd=root,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    log = proc.stdout
    (root/"log").write_text(log)
    if mutate:
        need("assertion got status invalid" in log and "1 invalid" in log, log[-1200:])
        return
    n = src.count("/*@ assert ")
    need(proc.returncode==0 and "No errors or warnings raised during the analysis." in log and
         "  0 alarms generated by the analysis." in log and
         "100% of the logical properties reached have been proven." in log and
         re.search(r"Assertions\s+"+str(n)+r" valid\s+0 unknown\s+0 invalid\s+"+str(n)+r" total",log)
         and re.search(r"Preconditions\s+[1-9]\d* valid\s+0 unknown\s+0 invalid",log),log[-1950:])
    need("completion ∈ "+("{1}" if p else "{0; 1}") in log,log[-1500:])
    unknown = [x.strip() for x in log.splitlines() if "cannot evaluate" in x]
    need(all(x=="cannot evaluate ACSL term, unsupported ACSL construct: logic function memset"
             for x in unknown),unknown)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory",action="store_true")
    parser.add_argument("--emit",action="store_true")
    parser.add_argument("--model",choices=MODELS,action="append")
    parser.add_argument("--work",type=Path)
    args = parser.parse_args()
    need(not (args.emit and args.inventory),"recording requires a live replay")
    version = "25.0-beta (Manganese)"
    if not args.inventory:
        need(subprocess.check_output([EVA,"-version"],text=True).startswith(version),"Eva release")
    report = [version, "Schedules.lean "+sha(SCHEDULES.read_bytes())]
    total = checks = 0
    with tempfile.TemporaryDirectory() as tmp:
        base = (args.work or Path(tmp)).resolve()
        for model in args.model or MODELS:
            for ordinary in (False,True):
                body = field(ordinary)
                for p in (list(PROFILES) if ordinary else [0,*PROFILES]):
                    label = f"{model}-{'ordinary' if ordinary else 'volatile'}-{p or 'other'}"
                    src = source(model,p,ordinary)
                    if not args.inventory:
                        solve(base/label,model,p,ordinary,src,body)
                    n = src.count("/*@ assert ")
                    line = f"{label} {n} "+sha(src.encode())+" "+sha(body.encode())
                    report.append(line)
                    total += n
                    checks += 1
                    if not args.inventory:
                        print(line,file=sys.stderr,flush=True)
        if not args.inventory:
            solve(base/"mutant","int16",128,False,source("int16",128,False),field(False),True)
        report.append("Incorrect tape size rejected.")
    path = HERE/"CONTEXT.txt"
    if args.emit:
        print("\n".join(report))
    else:
        need(not args.model and report==path.read_text().splitlines(),path)
    print(f"Eva context and tape sizing, {checks} analyses, {total} source assertions",file=sys.stderr if args.emit else sys.stdout)

if __name__=="__main__":
    main()
