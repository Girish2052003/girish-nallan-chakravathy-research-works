"""Translation check for the six projections to a limb-by-limb copy."""
from pathlib import Path

import re
import sys
import os
import subprocess
import tempfile
HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import defined
from handoff import MODES, CBMC, need, sha
import add

def generate():
    view = defined.field()
    need(view.count(defined.COPY)==1 and len(defined.ADAPTERS)==6, "copy function")
    for whole,copy in defined.ADAPTERS:
        need(add.annotated("field").count(whole)==view.count(copy)==1,whole)
    return '''#include "internal.h"
#include <assert.h>
''' + defined.COPY + '''
extern ch_num nondet_num(void);
void compare(void)
{
    ch_num src, before, expected, actual;
    unsigned i;
    src = nondet_num();
    before = src;
    actual = nondet_num();
    expected = src;
    initialized_copy(&actual,&src);
    for (i = 0; i < CH_LIMBS; ++i) {
        assert(actual.v[i] == expected.v[i]);
        assert(src.v[i] == before.v[i]);
    }
}
'''

def check(d,mode,negative=False):
    flags = list(MODES[mode])
    if mode=="ILP32" and os.environ.get("I386_HEADERS"):
        flags += ["-I"+os.environ["I386_HEADERS"],"-I/usr/include/x86_64-linux-gnu"]
    cmd = [CBMC,*flags,"--c89","--function","compare","--unwind","67",
           "--unwinding-assertions","--bounds-check","--pointer-check","--pointer-overflow-check",
           "--signed-overflow-check","--unsigned-overflow-check","--div-by-zero-check",
           "--undefined-shift-check","--drop-unused-functions","--slice-formula","entry.c"]
    proc = subprocess.run(cmd,cwd=d,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    data = proc.stdout
    if negative:
        need(proc.returncode==10 and "VERIFICATION FAILED" in data and
             "assertion actual.v[i] == expected.v[i]: FAILURE" in data,
             "\n".join(s for s in data.splitlines() if "FAILURE" in s)+data[-360:])
        return "Omitted final limb rejected."
    match = re.search(r"^\*\* 0 of (\d+) failed \(1 iterations\)$",data,re.M)
    need(proc.returncode==0 and match and "VERIFICATION SUCCESSFUL" in data,"\n".join(s for s in data.splitlines() if "FAILURE" in s)+data[-360:])
    properties = [s for s in data.splitlines() if s.endswith(": SUCCESS")]
    need(len(properties)==int(match[1]) and any("assertion actual.v[" in s for s in properties),data[-1400:])
    return f"{mode} {match[1]} "+sha("\n".join(properties).encode())

def main():
    text = generate()
    rows = ["harness "+sha(text.encode())]
    file = HERE/"COPY.txt"
    if sys.argv[1:]==["--inventory"]:
        data = file.read_text().splitlines()
        need(len(data)==5 and data[0]==rows[0] and data[-1]=="Omitted final limb rejected.",file)
        for line,mode in zip(data[1:-1],MODES,strict=True):
            need(re.fullmatch(mode+r" [1-9]\d* [0-9a-f]{64}",line),line)
        count = sum(int(s.split()[1]) for s in data[1:-1])
        print(f"3 CBMC struct assignment checks, {count} property instances")
        return
    need(sys.argv[1:] in ([],["--emit"]),"arguments")
    with tempfile.TemporaryDirectory() as work:
        d=Path(work)
        for f in ("internal.h","chord.h"):
            (d/f).write_bytes((add.ROOT/f).read_bytes())
        (d/"entry.c").write_text(text)
        rows.extend(check(d,mode) for mode in MODES)
        need(text.count("i < CH_LIMBS;")==2,"loop sites")
        (d/"entry.c").write_text(text.replace("i < CH_LIMBS;","i+1 < CH_LIMBS;",1))
        rows.append(check(d,"LP64",True))
    print("\n".join(rows))
    if not sys.argv[1:]:
        need(file.read_text().splitlines()==rows,file)

if __name__=="__main__":
    main()
