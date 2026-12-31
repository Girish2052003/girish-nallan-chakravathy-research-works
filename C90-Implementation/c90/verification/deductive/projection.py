"""Cross-check value-preserving substitutions in the WP supplements.

Only the scalar and limb representations are used by this harness. In
particular CBMC LP32 and Frama-C x86_16 have different size_t models.
"""
from pathlib import Path
import argparse
import os
import re
import subprocess
import sys
import tempfile

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import defined
import coords
import add
from handoff import MODES, CBMC, need, sha
import api_cases

CASES={**MODES,"LP32-int16":["--arch","i386","--LP32"]}
DATA={
    # int, unsigned long and limb widths. No sizeof(size_t) arithmetic.
    "LP64":(32,64,32), "LP64-small":(32,64,16),
    "ILP32":(32,32,16), "LP32-int16":(16,32,16),
}

def harness():
    action=add.source("action").read_text()
    pt=action[action.index("typedef struct {"):action.index("} point;")+8]
    need(pt.strip().endswith("} point;"),"point declaration")
    before=action.splitlines()
    after=coords.copies(action).splitlines()
    need(len(before)==len(after),"copy shape")
    changes=[(x.strip(),y.strip()) for x,y in zip(before,after) if x!=y]
    need(len(changes)==12,"copy count")
    for src,stmt in changes:
        dest,source=src[:-1].split(" = ")
        def component(name,part):
            if name.startswith("*"):
                return name[1:] if not part else "&"+name[1:]+"->"+part
            return "&"+name+("."+part if part else "")
        def one(part):
            return "initialized_copy("+component(dest,part)+","+component(source,part)+");"
        fields=("x","z") if stmt.count("initialized_copy(")==2 else ("",)
        need(stmt==" ".join(one(z) for z in fields),src)
    cut=api_cases.cases(add.annotated("chord"))
    i=cut.index("static int status_ch_encaps(")
    impl=cut[i:cut.index("\n}",i)+2]
    base=add.source("chord").read_text()
    ref=re.findall(r"^    return CH_RETRY\*\(1-found\).*;$",base,re.M)
    need(len(ref)==1 and impl.count(ref[0])==7,"status expression")
    return '''#include "internal.h"
''' + pt + "\n" + defined.COPY + "\n" + impl + '''
extern unsigned nondet_word(void);
extern unsigned long nondet_carry(void);
extern point nondet_fresh(void);
extern int nondet_signed_value(void);
void witness(void)
{
    point p, dst, expected;
    unsigned i, bits;
    unsigned long borrow;
    int ok, found, result;
    p=nondet_fresh();
    dst=nondet_fresh();
    expected=p;
    initialized_copy(&dst.x,&p.x);
    initialized_copy(&dst.z,&p.z);
    __CPROVER_assert(sizeof(unsigned)*CHAR_BIT==IW,"int width");
    __CPROVER_assert(sizeof(unsigned long)*CHAR_BIT==LW,"long width");
    __CPROVER_assert(sizeof(ch_word)*CHAR_BIT==DW && CH_W==DW,"limb width");
    for(i=0;i<CH_LIMBS;++i){
        __CPROVER_assert(dst.x.v[i]==expected.x.v[i],"X copy");
        __CPROVER_assert(dst.z.v[i]==expected.z.v[i],"Z copy");
        __CPROVER_assert(p.x.v[i]==expected.x.v[i] && p.z.v[i]==expected.z.v[i],"source");
    }
    bits=nondet_word();
    borrow=nondet_carry();
    __CPROVER_assert((bits|0U)==bits,"bit count");
    __CPROVER_assert(((unsigned)borrow|0U)==(unsigned)borrow,"borrow cast");
    ok=nondet_signed_value();
    found=nondet_signed_value();
    __CPROVER_assume((ok==0 || ok==1) && (found==0 || found==1));
    __CPROVER_assert((ok==1)==ok,"inverse status");
    __CPROVER_assert((unsigned)(ok==1)==(unsigned)ok,"zero bit");
''' + ref[0].replace("return ","result = ") + '''
    __CPROVER_assert(status_ch_encaps(found,ok)==result,"encapsulation expression");
    __CPROVER_assert(CH_RETRY<=result && result<=CH_OK,"status range");
}
'''

def run(d,mode,negative=False):
    iw,lw,dw=DATA[mode]
    opts=CASES[mode].copy()
    if mode=="ILP32" and os.getenv("I386_HEADERS"):
        opts+=["-I"+os.environ["I386_HEADERS"],"-I/usr/include/x86_64-linux-gnu"]
    if mode=="LP32-int16":
        opts+=["-Istubs"]
        stubs=d/"stubs"
        stubs.mkdir()
        (stubs/"limits.h").write_text("#define UINT_MAX 65535U\n#define ULONG_MAX 4294967295UL\n#define CHAR_BIT 8\n")
        (stubs/"stddef.h").write_text("typedef unsigned long size_t;\n")
    proc=subprocess.run([CBMC,*opts,"--c89",f"-DIW={iw}",f"-DLW={lw}",f"-DDW={dw}",
        "--function","witness","--drop-unused-functions","--unwind","67","--unwinding-assertions",
        "--bounds-check","--pointer-check","--pointer-overflow-check","--signed-overflow-check",
        "--unsigned-overflow-check","--undefined-shift-check","entry.c"],cwd=d,text=True,
        stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    log=proc.stdout
    if negative:
        need(proc.returncode==10 and re.search(r"Z copy: FAILURE",log),log[-900:])
        return "Reversed source coordinate rejected."
    match=re.search(r"^\*\* 0 of (\d+) failed \(1 iterations\)$",log,re.M)
    props=[s for s in log.splitlines() if s.endswith(": SUCCESS")]
    labels=re.findall(r"^\[witness\.assertion\.\d+\] line \d+ (.+): SUCCESS$",log,re.M)
    need(proc.returncode==0 and match and "VERIFICATION SUCCESSFUL" in log and
         int(match[1])==len(props) and len(labels)==12,log[-1500:])
    return mode+" "+str(len(props))+" "+sha("\n".join(props).encode())

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--inventory",action="store_true")
    parser.add_argument("--emit",action="store_true")
    args=parser.parse_args()
    code=harness()
    top=["harness "+sha(code.encode()),"curve view "+sha(coords.source().encode())]
    file=HERE/"PROJECTION.txt"
    if args.inventory:
        rows=file.read_text().splitlines()
        need(rows[:2]==top and rows[-1]=="Reversed source coordinate rejected.",file)
        for k,r in zip(CASES,rows[2:-1],strict=True):
            need(re.fullmatch(k+r" [1-9]\d* [0-9a-f]{64}",r),k)
        print(f"{len(CASES)} CBMC value comparisons, {sum(int(r.split()[1]) for r in rows[2:-1])} property instances")
        return
    need(subprocess.check_output([CBMC,"--version"],text=True).startswith("6.11.0"),"CBMC")
    with tempfile.TemporaryDirectory() as work:
        d=Path(work)
        for f in ("chord.h","internal.h"):
            (d/f).write_bytes((add.ROOT/f).read_bytes())
        (d/"entry.c").write_text(code)
        rows=top.copy()
        for mode in CASES:
            rows.append(run(d,mode))
        (d/"entry.c").write_text(code.replace("&dst.z,&p.z","&dst.z,&p.x"))
        rows.append(run(d,"LP64",True))
        if not args.emit:
            need(rows==file.read_text().splitlines(),file)
        print("\n".join(rows))

if __name__=="__main__":
    main()
