"""Reissue the core, checked and tape object graphs against one call table."""
from pathlib import Path
import runpy
import sys
import subprocess
from collections import Counter

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"trace"))
import capture
from capture import need,sha,tool
import certify
from frame import Function
from depend import SIG,REG,parameters
from certify import HEADER,FOOTER,signature,analyze,generate,ORDINAL

C90 = capture.C90
CORE = list(capture.UNITS)
BASE = set(SIG)
checked = runpy.run_path(str(HERE.parent/"checked-trace"/"audit.py"))
WRAPPERS = set(SIG)-BASE
TAPE = dict(ch_tape_keygen="pppp",ch_tape_encaps="pppppp",
            ch_tape_keygen_bytes="p",ch_tape_encaps_bytes="p",tape_read="ppp")
SIG.update(TAPE)
certify.UNITS = CORE+["checked","tape"]
for name in sorted(WRAPPERS|set(TAPE)):
    certify.SYMBOLS.append(name)
    ORDINAL[name] = len(certify.SYMBOLS)
need(set(ORDINAL)==set(SIG) and len(SIG)==53,"incomplete symbol list")
need(parameters("rng")==parameters("tape_read"),"callback ABI")
# This certificate is for the instantiation in which both core indirect
# calls use the tape reader. The general-purpose callback build is separate.
ORDINAL["rng"] = ORDINAL["tape_read"]

def layout(mode):
    source = """
#include "tape.c"
#include <stddef.h>
typedef char cursor_layout[(sizeof(ch_cursor)==24 &&
    offsetof(ch_cursor,next)==0 && offsetof(ch_cursor,left)==8 &&
    offsetof(ch_cursor,width)==16 && sizeof(size_t)==8 &&
    offsetof(ch_sizes,sk_bytes)==8 && offsetof(ch_sizes,m_bytes)==24 &&
    sizeof(ch_sizes)==32) ? 1 : -1];
"""
    flags = ["-DCH_SMALL"] if mode==16 else []
    subprocess.run(["gcc",*capture.FLAGS,*flags,"-x","c","-fsyntax-only","-"],
                   text=True,input=source,check=True,cwd=C90/"tape",env=capture.ENV)

def tape(f):
    bypc = {i.pc:j for j,i in enumerate(f.rows)}
    review = {}
    def exact(pc,expected,premise=None):
        i = f.rows[bypc[pc]]
        need(i.op+" "+i.args==expected,i)
        if premise:
            origin = "result-ch_get_sizes" if i.op=="call" else "memory"
            key = f"{f.name}@{i.pc:x}:{origin}"
            review[key] = (premise,i.src,expected,i.note or "-")
    def linear(start,end):
        for j in range(bypc[start]+1,bypc[end]+1):
            need(f.pred[j]=={j-1},f.rows[j])
    n = f.name
    if n=="tape_read":
        exact(8,"mov rbp,rdi")
        exact(0xf,"cmp QWORD PTR [rdi+0x10],rdx","width")
        exact(0x20,"cmp QWORD PTR [rdi+0x8],rdx","left")
        exact(0x29,"mov rsi,QWORD PTR [rbp+0x0]","next")
        exact(0x32,"call memcpy")
        exact(0x3c,"add QWORD PTR [rbp+0x0],rdx")
        exact(0x45,"sub QWORD PTR [rbp+0x8],rdx")
        linear(0x20,0x45)
    elif n.endswith("_bytes"):
        pc = 0x67 if "keygen" in n else 0x97
        exact(pc-3,"mov rsi,rsp")
        exact(pc,"call ch_get_sizes","profile")
    else:
        key = "keygen" in n
        first,size,load,start,fn,call,post = ((0x150,0x15c,0x165,0x17f,0x185,0x1a1,0x1a6)
            if key else (0x258,0x26c,0x275,0x29d,0x2a3,0x2c3,0x2c8))
        exact(first,"lea r14,[rsp+0x10]")
        exact(0x159 if key else 0x265,"mov rsi,r14")
        exact(size,"call ch_get_sizes","profile")
        exact(load,"mov rax,QWORD PTR [rsp+0x18]" if key else
                   "mov rax,QWORD PTR [rsp+0x28]","profile")
        if not key:
            exact(0x283,"mov rdx,rax")
            exact(0x286,"shr rdx,0x38")
            exact(0x28a,"jne 206")
        exact(start,"mov rax,r12")
        exact(start+3,"mov rcx,r14" if key else "mov r9,r14")
        exact(fn,"lea rdx,[rip+0xfffffffffffffe74]" if key else
                 "lea r8,[rip+0xfffffffffffffd56]")
        exact(call-15,"mov QWORD PTR [rsp+0x10],rbp")
        exact(call-10,"mov QWORD PTR [rsp+0x18],r12")
        exact(call-5,"mov QWORD PTR [rsp+0x20],rax")
        exact(call,"call ch_checked_keygen" if key else "call ch_checked_encaps")
        exact(post,"cmp QWORD PTR [rsp+0x18],0x0","final-left")
        linear(first,post)
    steps,arcs = analyze(f,review)
    if n.startswith("ch_tape_") and not n.endswith("_bytes"):
        arg = "rdx" if key else "r8"
        need(all(not steps[j].kills & REG[arg] for j in range(bypc[fn]+1,bypc[call])),arg)
        need(all(not steps[j].kills & REG["r14"] for j in range(bypc[first]+1,bypc[call])),n)
    print(n,"instructions",len(steps),"edges",len(arcs),
          "branches",sum("branch" in s.watch for s in steps.values()),
          "addresses",sum("address" in s.watch for s in steps.values()))
    for site,(kind,line,instr,note) in sorted(review.items()):
        print("premise",site,kind,line,instr,note)
    return generate(f,steps,arcs)

def emit(out,name,value):
    dst = out/(name+".lean")
    with dst.open("x") as stream:
        stream.write(value)
    print("generated",dst.name,sha(dst.read_bytes()))

def main(out):
    for exe in ("gcc","objdump","nm"):
        print(tool(exe,"--version").splitlines()[0])
    emit(out,"BuildABI",signature())
    review = certify.contracts()
    saved = []
    for mode in (32,16):
        print("flags",*capture.FLAGS,*(["-DCH_SMALL"] if mode==16 else []))
        layout(mode)
        seen = set()
        targets = Counter()
        for sub,units in [("",CORE),("checked",["checked"]),("tape",["tape"])]:
            capture.C90 = C90/sub
            capture.UNITS = units
            if sub=="checked":
                checked["abi"](mode)
            for unit,digest,code,funcs in capture.objects(mode):
                print(unit+".o",digest,"text",code)
                if sub=="tape":
                    need(set(funcs)==set(TAPE),funcs.keys())
                    saved.append(digest)
                source = HEADER
                for name,rows in funcs.items():
                    need(name in SIG and name not in seen,name)
                    seen.add(name)
                    f = Function(mode,unit,name,rows)
                    if sub=="tape":
                        source += tape(f)
                    elif sub=="checked":
                        source += checked["check"](f)
                    else:
                        steps,arcs = analyze(f,review.pop((mode,name),{}))
                        source += generate(f,steps,arcs)
                        for s in steps.values():
                            if s.call=="rng":
                                targets[name] += 1
                                need(any(a[0]==s.i.pc and a[8]==ORDINAL["tape_read"] for a in arcs),name)
                                print("indirect",name,hex(s.i.pc),"requires tape_read")
                emit(out,"Build"+str(mode)+unit.capitalize(),source+FOOTER)
        need(set(SIG)==seen,seen^set(SIG))
        need(targets=={"ch_keygen":1,"ch_encaps":1},targets)
        emit(out,"Build"+str(mode)+"Library",certify.library(mode))
        print("mode",mode,"nested function graphs",len(seen),"callback links",sum(targets.values()))
    need(len(saved)==2 and saved[0]==saved[1] and not review,"unaccounted input")
    print("Both complete call tables generated with the tape_read provider assumption.")

if __name__=="__main__":
    main(Path(sys.argv[1]))
