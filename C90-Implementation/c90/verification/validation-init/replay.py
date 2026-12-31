"""Fresh validation WP runs, including RTE initialization guards and two negative controls."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from annot import ROOT, need, read, source

MODELS = {
    "lp64": ("x86_64", "-UCH_SMALL"),
    "short": ("x86_64", "-DCH_SMALL"),
    "ilp32": ("x86_32", "-UCH_SMALL"),
    "int16": ("x86_16", "-UCH_SMALL"),
}
UNITS = ("collect","ch_valid","copy_num","view_inputs")
REQUIRED = {
    "ch_valid": ("loop_invariant_seen_prefix", "loop_invariant_indices_prefix",
                 "loop_invariant_seen_active", "loop_invariant_recorded", "ensures_bit", "ensures_rejected_length"),
    "collect": ("variant", "assert_smaller_left", "assert_smaller_right",
                "ensures_product", "ensures_state", "ensures_code", "ensures_preserved_length"),
    "copy_num": ("ensures_exact_copy",),
    "view_inputs": ("ensures_held_x", "ensures_held_z", "ensures_held_f", "assigns"),
}
CHECKS = {
    "indices_prefix": ("indices[count++] = i;","count++;"),
    "seen_prefix": ("seen[i] = 0;","(void)i;"),
}
TOOL = os.environ.get("FRAMAC_WP","frama-c")
EVIDENCE = HERE/"results"


def digest(s):
    return hashlib.sha256(s.encode("ascii")).hexdigest()


def unique(pairs):
    out = dict(pairs)
    need(len(out)==len(pairs),"duplicate identifier")
    return out


def flags(model,fn,control=None):
    mach,flag = MODELS[model]
    args = ["-wp","-wp-rte","-wp-volatile","-rte-initialized",fn,
            "-wp-fct",fn,"-wp-split","-wp-no-pruning","-wp-check-memory-model","-wp-no-simplify-is-cint",
            "-wp-cache","none","-wp-par","1","-wp-prover","qed,cvc4,z3",
            "-wp-timeout","2" if control else "6","-machdep",mach,
            "-cpp-extra-args=-I@ROOT@ "+flag+" -UCH_TEST_TINY",
            "-wp-report-json","proof.json","-print","-ocode","annotated.c","unit.c"]
    if control:
        args += ["-wp-prop",control]
    return args


def run(root,model,fn,control=None):
    code = source()
    if control:
        old,new = CHECKS[control]
        need(code.count(old)==1, "mutation site")
        code = code.replace(old,new)
    root.mkdir(exist_ok=False,parents=True)
    (root/"unit.c").write_bytes(code.encode("ascii"))
    argv = [arg.replace("@ROOT@",str(ROOT)) for arg in flags(model,fn,control)]
    print(f"WP {root.name}",file=sys.stderr,flush=True)
    logpath = root/"wp.log"
    with logpath.open("w") as out:
        proc = subprocess.run([TOOL,*argv],cwd=root,stdout=out,stderr=subprocess.STDOUT)
    log = logpath.read_text()
    need(proc.returncode==0, log[-1500:])
    need(read(root/"unit.c")==code,"input drift")
    need("Warning:" not in log, log[:1500])
    need(re.findall(r"^\[rte:annot\] annotating function (\w+)$",log,re.M)==[fn],"RTE selection")
    data = json.loads(read(root/"proof.json"),object_pairs_hook=unique)
    need(set(data["wp:functions"])=={fn},"WP selection")
    report = data["wp:global"]["wp:main"]
    n = report["total"]
    need(n>0 and re.search(r"Proved goals:\s+%d / %d\b"%(report.get("valid",0),n),log),
         log[-1000:])
    section = data["wp:functions"][fn]
    need(section["wp:section"]["wp:main"]["total"]==n,fn)
    errors = re.findall(r"^\[wp\] \[Failed\] Goal (\w+)",log,re.M)
    if control:
        key = fn+"_loop_invariant_"+control
        row = section[key]["wp:main"]
        need(row["total"]==n and row.get("valid",0)==report.get("valid",0)<n and
             any(e.startswith("typed_"+key+"_preserved") for e in errors),control)
        return
    need(n==report.get("valid",0) and not errors,errors or report)
    props = {}
    for key,proof in section.items():
        if key=="wp:section":
            continue
        row = proof["wp:main"]
        need(row["total"]==row["valid"]>0,row)
        props[key]=row["total"]
    need(sum(props.values())==n,fn)
    ast = (root/"annotated.c").read_text()
    bits=32 if model=="lp64" else 16
    word="int" if bits==32 else r"short(?: int)?"
    need(re.search(r"typedef unsigned "+word+r" ch_word;",ast) and
         f"ch_word v[((1030 + {bits}) - 1) / {bits}]" in ast and
         "unsigned int primes[131]" in ast,"machine layout "+model)
    guards = [" ".join(x.split()) for x in
              re.findall(r"/\*@\s*assert\s+rte:\s*initialization:\s*(.*?)\s*\*/",ast,re.S)]
    return props, guards


def report(model,items):
    lines = [model+" "+" ".join(MODELS[model]),"generated "+digest(source())]
    for name in ("chord.h","internal.h","action.c"):
        lines.append(name+" "+digest(read(ROOT/name)))
    lines.append("layout 32 bits 33 limbs 131 slots" if model=="lp64" else
                 "layout 16 bits 65 limbs 131 slots")
    args = [flags(model,fn) for fn in UNITS]
    if model=="lp64":
        args += [flags(model,"ch_valid",k) for k in CHECKS]
        lines.extend("negative "+k+" preservation unproved" for k in CHECKS)
    lines += ["flags "+digest(json.dumps(args)),"function valid runtime initialization sha256"]
    totals = [0,0,0]
    need(set(items)==set(UNITS),"function coverage")
    for fn in UNITS:
        props,guards=items[fn]
        need(all(isinstance(n,int) and n>0 for n in props.values()),fn)
        must={fn+"_"+key for key in REQUIRED[fn]}
        if fn!="view_inputs":
            must.update((fn+"_loop_variant",fn+"_assigns"))
        need(must<=props.keys(),(fn,must-props.keys()))
        n_calls={"ch_valid":1,"collect":2,"copy_num":0,"view_inputs":0}[fn]
        # All 21 collector preconditions are checked at each call.
        called={k for k in props if k.startswith("collect_requires")}
        required={"collect_requires"+("_"+str(i) if i>1 else "")
                  for i in range(1,21*n_calls+1)}
        need(called==required,(fn,called^required))
        init_keys={k for k in props if "assert_rte_initialization" in k}
        expected={fn+"_assert_rte_initialization"+("_"+str(i) if i>1 else "")
                  for i in range(1,len(guards)+1)}
        need(init_keys==expected,(fn,init_keys^expected))
        counts = [sum(props.values()),sum(v for k,v in props.items() if "assert_rte" in k),
                  sum(props[k] for k in init_keys)]
        need(counts[0]>0 and len(guards)=={"collect":23,"ch_valid":19,"copy_num":4,"view_inputs":0}[fn],fn)
        if fn in ("collect","ch_valid"):
            need(counts[2]>=15 and all("\\initialized" in s for s in guards),fn)
        totals = [x+y for x,y in zip(totals,counts)]
        body = [f"goal {k} {props[k]}" for k in sorted(props)]
        body += [f"read {i} {g}" for i,g in enumerate(guards,1)]
        lines.append(" ".join([fn,*map(str,counts),digest("\n".join(body))]))
        lines.extend(body)
    lines.append("total "+" ".join(map(str,totals)))
    return "\n".join(lines)+"\n"


def inventory(model,text):
    items={}
    for line in text.splitlines():
        op,rest = line.split(" ",1)
        if op in UNITS:
            props,guards = {},[]
            items[op]=props,guards
        if op=="goal":
            name,n=rest.split()
            props[name]=int(n)
        if op=="read":
            guards.append(rest.split(" ",1)[1])
    need(text==report(model,items),"stored report drift "+model)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--inventory",action="store_true")
    mode.add_argument("--record",type=Path,help="write new reports to a separate directory")
    parser.add_argument("--work",type=Path,help="keep WP files under a fresh directory")
    parser.add_argument("--model",choices=MODELS,action="append")
    args = parser.parse_args()
    models = args.model or list(MODELS)
    need(len(models)==len(set(models)),"duplicate model")
    if not args.inventory:
        version = subprocess.check_output([TOOL,"-version"],text=True)
        need("25.0-beta (Manganese)" in version,version)
    if args.record:
        args.record.mkdir(parents=True,exist_ok=False)
    totals=[0,0,0]
    with tempfile.TemporaryDirectory() as work:
        root = (args.work or Path(work)).resolve()
        for model in models:
            path = EVIDENCE/(model+".txt")
            if args.inventory:
                text=read(path)
            else:
                if model=="lp64":
                    for k in CHECKS:
                        run(root/k,model,"ch_valid",k)
                items={fn:run(root/(model+"-"+fn),model,fn) for fn in UNITS}
                text=report(model,items)
                if args.record:
                    (args.record/path.name).write_text(text)
                else:
                    need(text==read(path),"replay mismatch "+model)
            inventory(model,text)
            counts = list(map(int,text.splitlines()[-1].split()[1:]))
            totals = [x+y for x,y in zip(totals,counts)]
    print("Stored inventory only." if args.inventory else "Fresh WP replay.",
          f"{totals[0]} goals including {totals[1]} runtime checks and {totals[2]} initialization obligations.")


if __name__=="__main__":
    main()
