"""Inventory of the additional model checks, proof inputs and replay outputs."""
from pathlib import Path
import hashlib
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
C = HERE.parent/"c90"
V = C/"verification"

def need(ok,key):
    if not ok:
        raise ValueError(f"Evidence mismatch in {key}")

def script(directory,tool,*args):
    sys.stdout.flush()
    subprocess.run([sys.executable,"-IB",tool,*args],cwd=directory,check=True,stderr=subprocess.STDOUT)

def bounds():
    for path,parts,last,headers in [
        (C/"tape/CBMC.txt",dict(sizes=76,position=19,read_step=104,keygen=167,encaps=167),
         "Rejected a cursor that advances one byte too little.",2),
        (V/"byte-loops/RESULTS.txt",dict(ch_clear=71,wipe=71,finish=56,pick=75,keep=48),
         "The nonzero store fails preservation as required.",3)]:
        rows = path.read_text().splitlines()
        need(rows[0]=="6.11.0 (cbmc-6.11.0)" and rows[-1]==last,path)
        i = headers
        for width in (64,32):
            for name,n in parts.items():
                if name in ("finish","pick","keep"):
                    term = "0u - ok" if name=="finish" else "0ul - (unsigned long int)(bit & 1u)"
                    need(rows[i].startswith("["+name+".overflow.1] line ") and
                         rows[i].endswith("arithmetic overflow on unsigned - in "+term+": FAILURE"),path)
                    i += 1
                need(rows[i]==f"{width} {name} ** 0 of {n} failed (1 iterations)",path)
                need(re.fullmatch(r"  properties [0-9a-f]{64}",rows[i+1]),path)
                i += 2
        need(i==len(rows)-1,path)
        print(f"{2*len(parts)} CBMC analyses, {2*sum(parts.values())} property instances in {path.parent.name}")
    print("Six separate unsigned-mask wrap diagnostics matched, both negative controls rejected")

def matrix():
    for level in ("light","full"):
        lines = ["gcc"]
        for n in (0,128,192,256):
            lines.append(f"Profile {n} size, guard, failure and erase tests passed")
            if n==0 or level=="full":
                lines.append(f"Profile {n} last-draw keypair, ciphertext, keys, tails and erasure passed")
        lines.extend(["  passed","clang-small","  passed","sanitize","  passed"])
        if level=="light":
            lines.extend(["i386","  passed","All four light runs agreed."])
        else:
            need(lines[1:7]==(C/"tape/I386.txt").read_text().splitlines(),"i386 tape prefix")
        need(lines==(C/"tape"/(level.upper()+".txt")).read_text().splitlines(),level)
    split = (C/"tape/I386-256.txt").read_text().splitlines()
    need(split==[lines[7],
                 "Profile 256 keygen matched including tails and erasure",
                 "Profile 256 encaps matched including tails and erasure",
                 "Profile 256 decapsulation matched"],"i386 split fixtures")
    print("Four light and three native full tape runs agree, i386 through profile 192")
    print("Three separate profile 256 tape operations on i386 matched the fixtures")


def graph():
    work = V/"source-flow"
    script(work,"extract.py")
    log = (work/"CHECKS.txt").read_text()
    need("'ChordFlow.certified' depends on axioms: [propext, Quot.sound]" in log and
         "'ChordFlow.indexedCertificate' depends on axioms: [propext, Quot.sound]" in log and
         "Lean rejected the invalid edge." in log and (work/"TOTALS.txt").read_text() in log,work)
    tr = V/"tape-trace"
    for line in (tr/"Reviewed.sha256").read_text().splitlines():
        h,path = line.split()
        need(h==hashlib.sha256((C/path).read_bytes()).hexdigest(),path)
    report = (tr/"Report.txt").read_text()
    proof = (tr/"CHECKS.txt").read_text()
    for mode in (32,16):
        need(f"mode {mode} nested function graphs 53 callback links 2" in report,tr)
        need(f"'Chord.C90.Trace.nested_{mode}'" in proof,tr)
        names = re.findall(r"^'Chord\.C90\.Trace\.(\w+)_"+str(mode)+r"_trace'",proof,re.M)
        need(len(names)==len(set(names))==53 and "tape_read" in names,mode)
    need(report.count("requires tape_read")==4,tr)
    print("Two nested object trace certificates with 53 function graphs each")

def main():
    bounds()
    matrix()
    graph()
    script(V/"deductive","prove.py","--inventory")
    script(V/"deductive","compare.py")
    script(V/"deductive","handoff.py","--inventory")
    script(V/"deductive","copy_check.py","--inventory")
    script(V/"deductive","projection.py","--inventory")
    script(V/"deductive","context.py","--inventory")
    for tool in ("run.py","receiver.py","routing.py","keygen.py"):
        script(V/"sampler-wp",tool,"--inventory")
    script(V/"deductive","transitions.py","--inventory")
    script(V/"tape-init","verify.py","--inventory")
    script(V/"provider","run.py","--inventory")
    script(V/"codec-init","run.py","--inventory")
    script(V/"shake-init","run.py","--inventory")
    script(V/"validation-init","replay.py","--inventory")
    script(HERE/"game-lift","audit.py")

if __name__=="__main__":
    main()
