"""CBMC checks of the tape and checked interfaces through both consumers."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import extract

MODELS={"LP64":["--arch","x86_64","--LP64"],
        "ILP32":["--arch","i386","--ILP32"]}
CBMC=os.environ.get("CBMC","cbmc")
TARGET=HERE/"RESULTS.txt"
C=extract.ROOT
VERSION="6.11.0 (cbmc-6.11.0)"
CONTROLS=[
    ("generation","cursor->next += n;","cursor->next += n-1;","src == tape + width*draws"),
    ("sending","i < 256;","i < 255;","examined == 256"),
    ("sending","valid & (1U-found)","valid & 1U","v == (unsigned)(eligible == (int)draws)"),
]

def need(value,name):
    if not value:
        raise ValueError(name)

def digest(b):
    return hashlib.sha256(b).hexdigest()

def run(work,model,profile,entry,control=None):
    opts=MODELS[model].copy()
    if model=="ILP32" and os.getenv("I386_HEADERS"):
        opts+=["-I"+os.environ["I386_HEADERS"],"-I/usr/include/x86_64-linux-gnu"]
    opts+=["--c89",f"-DPROFILE={profile}","-I"+str(C),"-I"+str(C/"tape"),
           "--bounds-check","--pointer-check","--pointer-overflow-check",
           "--signed-overflow-check","--div-by-zero-check","--undefined-shift-check",
           "--unwinding-assertions","--unwind","532","--unwindset","draw_message.0:10",
           "--drop-unused-functions","--slice-formula","--function",entry,"monitor.c"]
    if entry=="generation":
        ix=opts.index("--unwindset")
        del opts[ix:ix+2]
    print(work.name,flush=True,file=sys.stderr)
    proc=subprocess.run([CBMC,*opts],cwd=work,text=True,
        stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    log=proc.stdout
    (work/"log").write_text(log)
    if control:
        failed=[r for r in log.splitlines() if r.endswith(": FAILURE")]
        need(proc.returncode==10 and any(control in s for s in failed),failed or log[-1400:])
        return
    props=[r for r in log.splitlines() if r.endswith(": SUCCESS")]
    term=f"** 0 of {len(props)} failed (1 iterations)"
    need(proc.returncode==0 and term in log and "VERIFICATION SUCCESSFUL" in log
         and not re.search("WARNING|ERROR|FAILURE",log) and len(props)>150,log[-1500:])
    for name in ["observe","consume","ch_clear",entry]+(["pick","encrypt","pop"] if entry=="sending" else ["base_action"]):
        need(any(r.startswith("["+name+".assertion.") for r in props),name)
    return str(len(props))+" "+digest(("\n".join(sorted(props))+"\n").encode())

def main():
    arg=argparse.ArgumentParser()
    arg.add_argument("--inventory",action="store_true")
    arg.add_argument("--emit",action="store_true")
    arg.add_argument("--work",type=Path)
    opt=arg.parse_args()
    need(not (opt.emit and opt.inventory),"mode")
    src=extract.emit()
    body=(HERE/"monitor.c").read_bytes()
    rows=[VERSION,"selected.c "+digest(src.encode()),"monitor.c "+digest(body)]
    for file in ("chord.h","internal.h","tape/tape.h","checked/checked.h"):
        rows.append(file+" "+digest((C/file).read_bytes()))
    expected=None if opt.emit else TARGET.read_text().splitlines()
    if not opt.inventory:
        need(subprocess.check_output([CBMC,"--version"],text=True).strip()==VERSION,"CBMC")
    jobs=total=0
    with tempfile.TemporaryDirectory() as tmp:
        root=(opt.work or Path(tmp)).resolve()
        def setup(name,text):
            work=root/name
            work.mkdir(parents=True,exist_ok=False)
            (work/"monitor.c").write_bytes(body)
            (work/"selected.c").write_text(text)
            return work
        for model in MODELS:
            for profile in (128,192,256):
                for entry in ("generation","sending"):
                    name=f"{model}-{profile}-{entry}"
                    if opt.inventory:
                        row=expected[len(rows)]
                        need(re.fullmatch(name+r" [1-9]\d+ [a-f0-9]{64}",row),row)
                    else:
                        row=name+" "+run(setup(name,src),model,profile,entry)
                    need(int(row.split()[1])=={"generation":236,"sending":278}[entry],row)
                    jobs+=1
                    total+=int(row.split()[1])
                    rows.append(row)
        for i,(entry,old,new,control) in enumerate(CONTROLS):
            need(src.count(old)==1,old)
            text=src.replace(old,new)
            if not opt.inventory:
                run(setup("control-"+str(i),text),"LP64",128,entry,control)
            rows.append("Rejected "+digest(text.encode())+" "+control)
    if opt.emit:
        print("\n".join(rows))
    else:
        need(expected==rows,TARGET)
        print(f"Connected callbacks, {jobs} CBMC analyses, {total} property instances, {len(CONTROLS)} controls")

if __name__=="__main__":
    main()
