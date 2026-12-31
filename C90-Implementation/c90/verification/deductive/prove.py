"""Replay the scoped WP checks and verify the proof inventory.

Independent runs of the SMT provers can differ in which one first closes
an obligation. Store success, property identity, multiplicities and model
warnings separately from solver choice, elapsed times and process paths.
"""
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
import add
import defined
import progress
import coords
import api_cases

MODELS = {
    "lp64": ("x86_64","-UCH_SMALL"),
    "short": ("x86_64","-DCH_SMALL"),
    "ilp32": ("x86_32","-UCH_SMALL"),
    "int16": ("x86_16","-UCH_SMALL"),
}
UNITS = ("laws","field","shake","point","action","scalars","chord","api","boundary","initialized","opaque","inline","progress","curves","steps")
RENAME = {"ch_clear":"clear_bytes","wipe":"wipe_bytes"}
TOOL = os.environ.get("FRAMAC_WP","frama-c")


def need(ok,why):
    if not ok:
        raise ValueError(why)


def inputs(unit):
    if unit == "laws":
        text = add.LAWS
        names = re.findall(r"\blemma +(\w+):",text)
        need(len(names) == len(set(names)) == 21, names)
        return text, ["lemma_"+name for name in names]
    if unit=="curves":
        return coords.source(), ["start_curve","finish_curve","twice","carriers","prefix_count"]
    if unit=="steps":
        return coords.source(), ["multiple","differential","ratio_term"]
    if unit=="progress":
        return progress.source(), ["ch_valid"]
    if unit=="initialized":
        return defined.field(),[x for x in inputs("field")[1] if x not in ("select_words","power")]+["initialized_copy"]
    if unit=="inline":
        return defined.inline_power(),["power"]
    if unit=="opaque":
        return defined.field(),["select_words"]
    if unit in ("chord","api"):
        names = [name for name in add.chord().spans
                 if name.startswith("ch_")== (unit=="api")]
        need(len(names)==(3 if unit=="api" else 16),names)
        text=add.annotated("chord")
        if unit=="api":
            return api_cases.cases(text),["status_ch_encaps"]+names
        return text,names
    if unit == "scalars":
        return add.annotated("chord"), ["nibble","status_ch_keygen","status_ch_decaps"]
    sources = ("checked","tape") if unit == "boundary" else (unit,)
    names = [RENAME.get(k,k) for u in sources for k in getattr(add,u)().spans]
    return add.annotated(sources[-1]), names


def metadata(unit,model):
    mach,flag = MODELS[model]
    text, names = inputs(unit)
    # Each cut below is a WP goal of its own. In the 16-bit int
    # model ready() and the three assignments share a single word heap.
    if unit in ("field","initialized") and model == "int16":
        updates = ("    c->one = z;", "    ch_add(c, &c->two, &z, &z);", "    c->rr = z;")
        if unit == "initialized":
            updates = ("    initialized_copy(&c->one,&z);",updates[1],"    initialized_copy(&c->rr,&z);")
        for stmt in updates:
            need(text.count(stmt)==1,stmt)
            text = text.replace(stmt,stmt+"\n    /*@ assert ready(c); */")
    if unit == "curves" and model == "int16":
        # Separate the preservation argument across the writes to p.
        # Both maps belong to the same 16-bit memory class on this model.
        for stmt in ("initialized_copy(&p[0].x,a);",
                     "ch_select(&p[0].z, &c->one, base);",
                     "initialized_copy(&p[1].z,&p[0].z);"):
            need(text.count(stmt)==1,stmt)
            cuts = [r"    /*@ assert \initialized(c->"+x+".v + (0 .. CH_LIMBS-1)); */"
                    for x in ("one","half")]
            text = text.replace(stmt,stmt+"\n"+"\n".join(cuts))
    if unit == "initialized" and model == "ilp32":
        # In WP 25 a call result assigned through a same-width cast can
        # lose its initialization bit. Make the unsigned identity explicit.
        for args in ("&t, r, &c->p, c->words", "r, a, b, c->words"):
            stmt = "borrow = (unsigned)sub_words("+args+")"
            need(text.count(stmt+";")==1,stmt)
            text = text.replace(stmt+";",stmt+" | 0U;")
    if unit in ("action","progress") and model == "int16":
        # The recursive collector needs just the two length bounds. Prove
        # it with these weaker hypotheses, and check them at every call.
        i = text.index("static int collect(")
        start = text.rindex("/*@",0,i)
        part = text[start:i]
        need(part.count("requires ready(c);")==1,"collector")
        text = text[:start]+part.replace("requires ready(c);",
            "requires 1 <= c->n <= CH_MAX_N;\n    requires 1 <= c->words <= CH_LIMBS;")+text[i:]
    extra = []
    if unit in ("chord","api","scalars","boundary"):
        extra += ["-wp-no-simplify-land-mask"]
    if unit in ("scalars","api"):
        extra += ["-wp-split"]
    if unit in ("chord","api") and model == "int16":
        text=api_cases.expand(text)
    if unit in ("initialized","opaque","inline"):
        extra += ["-rte-initialized",",".join(names)]
    if unit in ("curves","steps"):
        extra += ["-rte-initialized",",".join(names),"-wp-alias-vars",
                  "tmp" if unit=="curves" else "left,right,sum"]
        if unit=="steps":
            extra += ["-wp-split"]
    if unit=="inline":
        extra += ["-inline-calls","ch_bits","-remove-inlined","ch_bits"]
    if unit != "laws":
        extra += ["-wp-no-simplify-is-cint","-wp-check-memory-model",
                  "-wp-fct",",".join(names)]
    return mach,flag,text,names,extra


def sha(data):
    return hashlib.sha256(data).hexdigest()


def common(unit,model):
    mach,flag,text,names,extra = metadata(unit,model)
    need(not re.search(r"\b(?:assumes|axiom|admit|admitted|ghost|admit_check)\b",text),unit)
    return [f"{model} {unit} {mach} {flag}",
            "annotated "+sha(text.encode("ascii")),
            "selection "+sha("\n".join(extra).encode("ascii"))]


def unique(items):
    result = dict(items)
    need(len(result)==len(items),"duplicate key in WP JSON")
    return result


def checked_count(row):
    q = row["wp:main"]
    n = q["total"]
    need(n > 0 and n == q.get("valid",0),q)
    return n


def function_rows(rows):
    counters = [0]*5
    lines = []
    for name in sorted(rows):
        goals = rows[name]
        entry = "\n".join(f"{key} {goals[key]}" for key in sorted(goals))
        counts = [sum(goals.values())]
        for marker in ("assert_rte","loop_invariant","_variant","requires"):
            counts.append(sum(v for k,v in goals.items() if marker in k))
        counters = [x+y for x,y in zip(counters,counts)]
        lines.append(" ".join([name, *map(str,counts),sha(entry.encode("ascii"))]))
    lines.append("total "+" ".join(map(str,counters)))
    return lines


def summary(unit,model,root):
    lines = common(unit,model)
    need((root/"entry.c").read_text()==metadata(unit,model)[2],"annotated input differs")
    data = json.loads((root/"result.json").read_text(),object_pairs_hook=unique)
    log = (root/"log").read_text()
    n = checked_count(data["wp:global"])
    need(re.search(r"Proved goals:\s+"+str(n)+r" / "+str(n)+r"\b",log),unit)
    need(not re.search(r"\[Failed\] Goal|[Uu]ser [Ee]rror|^.* : (?:Unknown|Timeout|Failed)$",log,re.M),unit)
    rows = {}
    if unit == "laws":
        for section in data["wp:axiomatics"].values():
            for name, result in section.items():
                if name != "wp:section":
                    rows[name] = {name:checked_count(result)}
    else:
        for name,section in data["wp:functions"].items():
            rows[name] = {k:checked_count(v) for k,v in section.items() if k != "wp:section"}
            need(sum(rows[name].values()) == checked_count(section["wp:section"]),name)
    need(sum(sum(g.values()) for g in rows.values()) == n, "inconsistent total")
    expected = set(inputs(unit)[1])
    need(set(rows) == expected, str(expected ^ set(rows)))
    lines += function_rows(rows)
    lines += [f"goal {name} {k} {v}" for name in sorted(rows) for k,v in sorted(rows[name].items())]
    warnings = re.findall(r"(?m)^\[.*?\].*?Warning:\s*\n((?:  .*\n)+)",log)
    if unit=="opaque":
        volatile = re.findall(r"^.*Warning: (unsafe (?:read|write)-access to volatile l-value) *$",log,re.M)
        need(sorted(volatile)==["unsafe read-access to volatile l-value","unsafe write-access to volatile l-value"],volatile)
        lines.extend("volatile "+v for v in sorted(volatile))
    else:
        volatile = []
    need(len(warnings)+len(volatile) == log.count("Warning:"), "unclassified WP warning")
    for w in warnings:
        need("Memory model hypotheses for function" in w,w)
        lines.append("requires "+" ".join(w.split()))
    return "\n".join(lines)+"\n"


def invoke(unit,model,root,mutation=False):
    root.mkdir(exist_ok=False,parents=True)
    mach,flag,text,names,extra = metadata(unit,model)
    if mutation:
        need(text.count("return (int)borrow;") == 0 and text.count("return (unsigned)borrow;") == 1,unit)
        text = text.replace("return (unsigned)borrow;","return 2U;")
        extra = ["-wp-fct","ch_lt"]
    (root/"entry.c").write_text(text)
    tools = "qed,cvc4,z3" if unit in ("initialized","opaque","inline","progress","api","curves","steps") or (unit in ("field","chord") and model=="int16") else "qed,z3,cvc4"
    volatile = "-wp-no-volatile" if unit=="opaque" else "-wp-volatile"
    opts = ["-wp","-wp-rte",volatile,"-wp-prover",tools,"-wp-par","1",
            "-wp-timeout",str(2 if mutation else 18),"-machdep",mach,
            "-cpp-extra-args="+" ".join(["-I"+str(add.ROOT/x) for x in ("","checked","tape")]+[flag]),
            "-wp-report-json","result.json","entry.c"]+extra
    with (root/"log").open("w") as log:
        proc = subprocess.run([TOOL]+opts,stdout=log,stderr=subprocess.STDOUT,cwd=root)
    log = (root/"log").read_text()
    if proc.returncode or not (root/"result.json").exists():
        raise ValueError(log[-2000:])
    if mutation:
        ob = json.loads((root/"result.json").read_text(),object_pairs_hook=unique)
        result = ob["wp:functions"]["ch_lt"]["ch_lt_ensures"]["wp:main"]
        need(result["total"] > result.get("valid",0), "negative control was proved")
        return "The invalid Boolean return left its postcondition unproved.\n"
    try:
        return summary(unit,model,root)
    except Exception:
        print("\n".join(s for s in log.splitlines() if "Failed]" in s or "Warning:" in s or "Proved goals" in s),file=sys.stderr)
        raise


def inventory(base):
    library = {name for u in add.UNITS for name in getattr(add,u)().spans}
    generated = {k for unit in UNITS[1:] for k in inputs(unit)[1]}
    need(len(library) == sum(len(getattr(add,u)().spans) for u in add.UNITS),"duplicate function")
    need({RENAME.get(n,n) for n in library} == generated - set(inputs("scalars")[1]) - {"initialized_copy","status_ch_encaps"},"unassigned functions")
    totals = [0]*5
    curve_total = [0]*5
    ci = 0
    progress_total = [0]*5
    supplemental = [0]*5
    init = 0
    for model in MODELS:
        for unit in UNITS:
            lines = (base/f"{model}-{unit}.txt").read_text().splitlines()
            need(lines[:3] == common(unit,model), (model,unit))
            names = set(inputs(unit)[1])
            rows = lines[3:3+len(names)]
            need([s.split()[0] for s in rows] == sorted(names),unit)
            sums = [0]*5
            for line in rows:
                need(re.fullmatch(r"\w+ (?:\d+ ){5}[0-9a-f]{64}",line),line)
                fields = list(map(int,line.split()[1:6]))
                need(fields[0] > 0 and all(i <= fields[0] for i in fields),line)
                sums = [x+y for x,y in zip(sums,fields)]
            need(lines[3+len(names)] == "total "+" ".join(map(str,sums)),unit)
            rest = lines[4+len(names):]
            goals = {name:{} for name in names}
            while rest and rest[0].startswith("goal "):
                _,name,key,v = rest.pop(0).split()
                need(key not in goals[name] and int(v)>0,key)
                goals[name][key] = int(v)
            need(lines[3:4+len(names)] == function_rows(goals),unit+" goal index")
            if unit=="opaque":
                need(rest[:2]==["volatile unsafe read-access to volatile l-value",
                                "volatile unsafe write-access to volatile l-value"],unit)
                rest = rest[2:]
            need(all(s.startswith("requires Memory model hypotheses for function ") for s in rest),unit)
            if unit in ("curves","steps"):
                curve_total = [x+y for x,y in zip(curve_total,sums)]
                ci += sum(n for group in goals.values() for prop,n in group.items()
                          if "assert_rte_initialization" in prop)
            elif unit=="progress":
                progress_total = [x+y for x,y in zip(progress_total,sums)]
                need(sums[3]==6,"three decreasing loops")
            elif unit in ("initialized","opaque","inline"):
                supplemental = [x+y for x,y in zip(supplemental,sums)]
                init += sum(n for group in goals.values() for prop,n in group.items()
                            if "assert_rte_initialization" in prop)
            else:
                totals = [x+y for x,y in zip(totals,sums)]
    n=sum(row[0] for row in (totals,curve_total,progress_total,supplemental))
    print(f"{n} WP goals across {len(MODELS)*len(UNITS)} records in the deductive package")
    print(f"WP maps {len(library)} library functions to {len(generated)} proof functions over {len(MODELS)} layouts")
    print("WP verified goal instances, RTE, loop invariants, variants, requires:",*totals)
    print("WP curve initialization supplement, same columns:",*curve_total)
    print(f"Of these, {ci} RTE initialization checks in the curve supplement.")
    print("WP validator progress supplement, same columns:",*progress_total)
    print("WP field initialization supplement, same columns:",*supplemental)
    print(f"Of these, {init} RTE initialization checks. The opaque mask uses ordinary-memory semantics.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory",action="store_true")
    parser.add_argument("--work",type=Path)
    parser.add_argument("--unit",choices=UNITS,action="append")
    parser.add_argument("--model",choices=MODELS,action="append")
    parser.add_argument("--record",type=Path,help="write new summaries to a separate empty review directory")
    args = parser.parse_args()
    base = HERE/"results"
    if args.inventory:
        inventory(base)
        return
    version = subprocess.check_output([TOOL,"-version"],text=True).strip()
    need(version.startswith("25.0-beta (Manganese)"),version)
    print(version,flush=True)
    if args.record:
        args.record.mkdir(parents=True,exist_ok=True)
        need(args.record.resolve() != base.resolve(), "use a review directory")
    with tempfile.TemporaryDirectory() as work:
        root = (args.work or Path(work)).resolve()
        print(invoke("field","lp64",root/"control",True),end="",flush=True)
        for model in args.model or MODELS:
            for unit in args.unit or UNITS:
                label = model+"-"+unit
                print(label,flush=True)
                out = invoke(unit,model,root/label)
                if args.record:
                    with (args.record/(label+".txt")).open("x") as f:
                        f.write(out)
                else:
                    need((base/(label+".txt")).read_text() == out,label+" changed")
                print(next(s for s in out.splitlines() if s.startswith("total ")),flush=True)
    if not (args.model or args.unit):
        inventory(args.record or base)


if __name__ == "__main__":
    main()
