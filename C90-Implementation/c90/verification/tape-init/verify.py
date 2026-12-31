"""Fresh Frama-C/WP replay and deterministic inventory of the tape contracts."""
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
from extract import ROOT, build, read, require

MODELS = ("x86_64", "x86_32", "x86_16")
LOW = ("ch_get_sizes","ch_tape_keygen_bytes","ch_tape_encaps_bytes",
       "copy_row","volatile_bytes","erase_bytes")
HIGH = ("tape_read","erase_keygen","erase_encaps","ch_tape_keygen","ch_tape_encaps","join_rows","slice_ready","extend","draw_rows")
NAMES = LOW + HIGH
TOOL = os.environ.get("FRAMAC_WP","frama-c")
EVIDENCE = HERE/"RESULTS.txt"
WARNING = (r"\[wp:pedantic-assigns\] unit.c:\d+: Warning: *\n"
           r"  No \\from specification for assigned pointer 'state->next'\.\n"
           r"  Callers assumptions might be imprecise\.")


def digest(s):
    return hashlib.sha256(s.encode("ascii")).hexdigest()


def unique(pairs):
    out = dict(pairs)
    require(len(out)==len(pairs),"duplicate identifier")
    return out


def flags(model,names,mutation=False):
    selected = ",".join(names)
    provers = "qed,z3,cvc4" if names == LOW else "qed,cvc4,z3"
    args = ["-wp","-wp-rte","-wp-volatile","-rte-initialized",selected,
            "-wp-fct",selected,"-wp-check-memory-model","-wp-no-simplify-is-cint",
            "-wp-cache","none","-wp-par","1","-wp-prover",provers,
            "-wp-timeout","2" if mutation else "4","-machdep",model,
            "-cpp-extra-args=-I@TAPE@ -UCH_TEST_TINY",
            "-wp-report-json","proof.json","unit.c"]
    if mutation:
        args += ["-wp-prop","remaining"]
    return args


def run(root,model,names,mutation=False):
    code = build()
    if mutation:
        require(code.count("cursor->left -= n;")==1, "mutation site")
        code = code.replace("cursor->left -= n;","cursor->left -= n - 1;")
    root.mkdir(exist_ok=False,parents=True)
    (root/"unit.c").write_bytes(code.encode("ascii"))
    argv = [arg.replace("@TAPE@",str(ROOT/"tape")) for arg in flags(model,names,mutation)]
    print(f"WP {root.name}",file=sys.stderr,flush=True)
    proc = subprocess.run([TOOL,*argv],cwd=root,stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT,text=True,check=False)
    log = proc.stdout
    (root/"wp.log").write_text(log)
    require(proc.returncode==0,log[-1500:])
    require(read(root/"unit.c")==code,"input drift")
    require("Warning:" not in re.sub(WARNING,"",log),log[:1500])
    require(log.count("Warning:")==int("tape_read" in names),"unexpected warnings")
    require(sorted(re.findall(r"^\[rte:annot\] annotating function (\w+)$",log,re.M))
            ==sorted(names),"RTE selection")
    data = json.loads(read(root/"proof.json"),object_pairs_hook=unique)
    report = data["wp:global"]["wp:main"]
    n = report["total"]
    functions = data["wp:functions"]
    require(set(functions)==set(names),"WP selection")
    require(n>0 and re.search(r"Proved goals:\s+%d / %d\b"%(report.get("valid",0),n),log),
            log[-1000:])
    if mutation:
        key = "tape_read_ensures_remaining"
        row = functions["tape_read"][key]["wp:main"]
        require(n==1 and row["total"]==1 and row.get("valid",0)==report.get("valid",0)==0
                and "[Failed] Goal typed_"+key in log,"negative control failed")
        return {}
    errors = re.findall(r"^\[wp\] \[Failed\] Goal .*$",log,re.M)
    require(n==report.get("valid",0) and not errors,errors or report)
    def count(prop):
        row = prop["wp:main"]
        require(row["total"]==row["valid"]>0,row)
        return row["total"]
    rows = {}
    for fn,section in functions.items():
        rows[fn]={k:count(v) for k,v in section.items() if k!="wp:section"}
        require(sum(rows[fn].values())==count(section["wp:section"]),fn)
    require(sum(sum(row.values()) for row in rows.values())==n,report)
    return rows


def metadata():
    code = build()
    require(not re.search(r"\b(?:admit|admitted|axiom|ghost|admit_check)\b",code),"unexpected premise")
    require(code.count("assumes ")==2 and code.count("axiomatic ")==1,"behavior partitions")
    lines = ["Frama-C 25.0-beta (Manganese) / Qed / CVC4 1.8 / Z3 4.13.3",
             "generated "+digest(code)]
    for name in ("chord.h","checked/checked.h","tape/tape.h","tape/tape.c","field.c"):
        lines.append(name+" "+digest(read(ROOT/name)))
    args = [flags(m,fns) for m in MODELS for fns in (LOW,HIGH)]
    args.append(flags(MODELS[0],("tape_read",),True))
    lines += ["flags "+digest(json.dumps(args)),
              "warning wp:pedantic-assigns state->next has no dependency clause",
              "negative x86_64 cursor decremented by n-1 / remaining unproved",
              "model function valid runtime initialization sha256"]
    return lines


def format_report(models):
    lines = metadata()
    total = rte = init = 0
    require(set(models)==set(MODELS),"model coverage")
    for model in MODELS:
        rows = models[model]
        require(set(rows)==set(NAMES),"function coverage")
        for fn in NAMES:
            row = rows[fn]
            require(row and all(n>0 for n in row.values()),fn)
            n = sum(row.values())
            r = sum(v for k,v in row.items() if "assert_rte" in k)
            i = sum(v for k,v in row.items() if "assert_rte_initialization" in k)
            require(n >= r >= i > 0 or fn in ("erase_keygen","erase_encaps") and n >= r >= i,fn)
            total += n
            rte += r
            init += i
            props = " ".join(f"{k}={row[k]}" for k in sorted(row))
            lines += [f"{model} {fn} {n} {r} {i} {digest(props)}",props]
    lines.append(f"all goals {total} {rte} {init}")
    return "\n".join(lines)+"\n"


def inventory(expected):
    lines = expected.splitlines()
    pos = len(metadata())
    models = {}
    for model in MODELS:
        rows = {}
        for fn in NAMES:
            require(lines[pos].startswith(f"{model} {fn} "),fn)
            rows[fn] = unique([(k,int(v)) for k,v in
                               (s.split("=") for s in lines[pos+1].split())])
            pos += 2
        models[model] = rows
    require(expected==format_report(models),"source or property inventory drift")


def replay(root):
    version = subprocess.check_output([TOOL,"-version"],text=True)
    require("25.0-beta (Manganese)" in version,version)
    run(root/"negative",MODELS[0],("tape_read",),True)
    result = {}
    for model in MODELS:
        result[model] = {**run(root/(model+"-lower"),model,LOW),
                         **run(root/(model+"-upper"),model,HIGH)}
    return format_report(result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--inventory",action="store_true")
    mode.add_argument("--record",action="store_true")
    parser.add_argument("--work",type=Path,help="keep logs and generated files under a fresh path")
    args = parser.parse_args()
    if args.inventory:
        expected = read(EVIDENCE)
        inventory(expected)
        print("Checked stored inventory only.",expected.splitlines()[-1])
        return
    if args.work:
        args.work.mkdir(exist_ok=False,parents=True)
        report = replay(args.work.resolve())
    else:
        with tempfile.TemporaryDirectory() as work:
            report = replay(Path(work))
    if args.record:
        print(report,end="")
        return
    require(report==read(EVIDENCE),"property inventory drift")
    print("Fresh WP replay matched.",report.splitlines()[-1])


if __name__=="__main__":
    main()
