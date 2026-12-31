"""Fresh proof runs and a separate consistency check for the published inventory."""
from pathlib import Path
import argparse
import collections
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
C90 = HERE.parents[1]
sys.path.insert(0, str(HERE))
import extract

WP = os.environ.get("FRAMAC_WP", "frama-c")
CBMC = os.environ.get("CBMC", "cbmc")
CC = os.environ.get("CC", "cc")
MODELS = {
    "ILP32": ("x86_32", "-UCH_SMALL"),
    "LP64-small": ("x86_64", "-DCH_SMALL"),
    "LP64": ("x86_64", "-UCH_SMALL"),
    "int16": ("x86_16", "-UCH_SMALL"),
}
BUILDS = {
    "LP64": ["--arch", "x86_64", "--LP64", "-DEXPECT_BITS=32", "-DEXPECT_LIMB=32"],
    "LP64-small": ["--arch", "x86_64", "--LP64", "-DCH_SMALL", "-DEXPECT_BITS=32", "-DEXPECT_LIMB=16"],
    "ILP32": ["--arch", "i386", "--ILP32", "-DEXPECT_BITS=32", "-DEXPECT_LIMB=16"],
    "int16": ["--arch", "i386", "--LP32", "-DEXPECT_BITS=16", "-DEXPECT_LIMB=16"],
}
SOURCES = ("../../chord.c", "../../field.c", "../../chord.h", "../../internal.h",
           "../../shake.h", "../deductive/add.py", "../deductive/defined.py",
           "helpers.acsl", "pair.acsl", "bridge.in", "extract.py", "run.py", "check.sh")
VERSION = "Frama-C 25.0-beta (Manganese), WP with Qed, CVC4 1.8 and Z3 4.13.3, CBMC 6.11.0"
RECORD = HERE / "RESULTS.txt"


def need(ok, *msg):
    if not ok:
        raise ValueError(" ".join(map(str, msg)))


def digest(value):
    return hashlib.sha256(value).hexdigest()


def read(cwd, args, expected=0):
    proc = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT)
    need(proc.returncode == expected, args[0], proc.returncode, proc.stdout[-2000:])
    return proc.stdout


def prepare():
    wp, cb = extract.wp_source(), extract.bridge()
    header = [VERSION] + [f"{digest((HERE / p).read_bytes())}  {p}" for p in SOURCES]
    header.extend(["WP unit " + digest(wp.encode("ascii")),
                   "CBMC unit " + digest(cb.encode("ascii"))])
    return header, wp, cb


def setup(folder, wp, cb):
    need(read(folder, [WP, "-version"]).strip() == "25.0-beta (Manganese)", "WP version")
    provers = read(folder, [WP, "-wp-detect"])
    need("CVC4 1.8" in provers and "Z3 4.13.3" in provers, provers)
    need(read(folder, [CBMC, "--version"]).startswith("6.11.0"), "CBMC version")
    for path in ("internal.h", "chord.h", "shake.h"):
        (folder / path).write_bytes((C90 / path).read_bytes())
    for name, src in (("unit", wp), ("bridge", cb)):
        path = folder / (name + ".c")
        path.write_text(src, encoding="ascii")
        read(folder, [CC, "-std=c90", "-pedantic-errors", "-Wall", "-Wextra", "-Werror",
                      "-Wno-unused-parameter", "-Wno-unused-function", "-fsyntax-only", path])


def bmc(folder, cb, mode, function, control=False):
    flags = BUILDS[mode].copy()
    i386 = os.environ.get("I386_HEADERS")
    if mode in ("ILP32", "int16") and i386:
        flags.extend(["-I" + i386, "-I/usr/include/x86_64-linux-gnu"])
    source = "bridge.c"
    if control:
        source = "changed.c"
        if function == "compare":
            cb = extract.exact(cb, "initialized_copy(&dst->y,&m->y);",
                               "initialized_copy(&dst->y,&m->x);")
            failure = "assertion w.body.y.v[i] == target.y.v[i]: FAILURE"
        else:
            cb = extract.exact(cb, "return v | (b << j);", "return v + (b << j);")
            failure = "assertion v == expected: FAILURE"
        (folder / source).write_text(cb, encoding="ascii")
    cmd = [CBMC, *flags, "--c89", "--function", function, "--unwind", "67",
           "--unwinding-assertions", "--bounds-check", "--pointer-check",
           "--pointer-overflow-check", "--signed-overflow-check",
           "--unsigned-overflow-check", "--div-by-zero-check",
           "--undefined-shift-check", "--drop-unused-functions", "--slice-formula", source]
    log = read(folder, cmd, 10 if control else 0)
    anchor = f"{mode}-{function}" + ("-control" if control else "")
    (folder / (anchor + ".log")).write_text(log)
    if control:
        bad = [row for row in log.splitlines() if row.endswith(": FAILURE")]
        need("VERIFICATION FAILED" in log and failure in log and bad and
             all(row.startswith(f"[{function}.assertion.") for row in bad), log[-1800:])
        return f"CBMC rejected altered {function}"
    rows = sorted(line for line in log.splitlines() if line.endswith(": SUCCESS"))
    need(rows and f"** 0 of {len(rows)} failed (1 iterations)" in log
         and "VERIFICATION SUCCESSFUL" in log, log[-1800:])
    for marker in ("expected limb width", "expected int width"):
        need(any(marker + ": SUCCESS" in row for row in rows), marker, mode)
    return f"CBMC {mode} {function} {len(rows)} " + digest("\n".join(rows).encode("ascii"))


def unique(items):
    result = dict(items)
    need(len(result) == len(items), "duplicate WP JSON key")
    return result


def validated(node):
    status = node["wp:main"]
    n = status["total"]
    need(n > 0 and n == status.get("valid", 0), status)
    return n


def analyze(folder, names):
    text = (folder / "log").read_text()
    report = json.loads((folder / "report.json").read_text(), object_pairs_hook=unique)
    n = validated(report["wp:global"])
    need(re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", text, re.M)
         == [(str(n), str(n))], "WP totals", folder)
    valid = re.findall(r"^\[wp\] \[(?:Qed|CVC4 1\.8|Z3 4\.13\.3)\] Goal (\S+) : Valid\b",
                       text, re.M)
    need(len(valid) == len(set(valid)) == n, "WP result lines", folder)
    need(not re.search(r"^\[wp\] \[Failed\]| : (?:Timeout|Unknown|Failed)\b", text, re.M),
         "incomplete WP goals")
    annotated = re.findall(r"^\[rte:annot\] annotating function (\w+)$", text, re.M)
    need(sorted(names) == sorted(annotated), "RTE selection", annotated)
    warnings = re.findall(r"^\[wp\].*?Warning:\s*\n((?:  .*\n)+)", text, re.M)
    need(len(warnings) == text.count("Warning:"), "unexpected diagnostic", folder)
    warnings = sorted(" ".join(s.split()) for s in warnings)
    need(all("Memory model hypotheses for function" in x for x in warnings), warnings)
    rows = {}
    for fn, items in report["wp:functions"].items():
        goals = {k: validated(v) for k, v in items.items() if k != "wp:section"}
        need(sum(goals.values()) == validated(items["wp:section"]), fn)
        rows[fn] = goals
    need(sorted(names) == sorted(rows), names)
    axioms = report["wp:axiomatics"]
    need(list(axioms) == [""], "standalone lemmas expected")
    lemmas = {k: validated(v) for k, v in axioms[""].items() if k != "wp:section"}
    need(lemmas == {"lemma_bitand": 1, "lemma_masked": 1}
         and validated(axioms[""]["wp:section"]) == 2, lemmas)
    rows["lemmas"] = lemmas
    need(n == sum(sum(g.values()) for g in rows.values()), n)
    return rows, warnings


def solve(base, model, source, names):
    folder = base / model
    folder.mkdir()
    for path in ("internal.h", "chord.h", "shake.h"):
        (folder / path).write_bytes((base / path).read_bytes())
    (folder / "entry.c").write_text(source, encoding="ascii")
    print("WP", model, file=sys.stderr, flush=True)
    mach, flag = MODELS[model]
    functions = ",".join(names)
    args = [WP, "-wp", "-wp-rte", "-wp-volatile", "-wp-par", "1",
            "-wp-no-simplify-is-cint", "-wp-no-simplify-land-mask",
            "-wp-check-memory-model", "-wp-prover", "qed,cvc4,z3", "-wp-timeout", "18",
            "-wp-cache", "none", "-wp-no-cache-env", "-machdep", mach, "-cpp-extra-args="+flag,
            "-wp-ref-vars", "c", "-wp-unalias-vars", ",".join(extract.LOCALS),
            "-rte-initialized", functions,
            "-wp-report-json", "report.json", "entry.c"]
    with (folder / "log").open("w") as stream:
        proc = subprocess.run(args, cwd=folder, stdout=stream, stderr=subprocess.STDOUT)
    log = (folder / "log").read_text()
    need(proc.returncode == 0 and (folder / "report.json").is_file(), folder, log[-1800:])
    try:
        return analyze(folder, names)
    except Exception:
        print("\n".join(s for s in log.splitlines() if "[Failed]" in s or "Warning:" in s
                        or "Proved goals" in s), file=sys.stderr)
        raise


def render(header, tables, warnings, checks):
    """One line per goal identifier with its multiplicity in each model."""
    lines = header.copy()
    totals = collections.Counter()
    observed = {}
    for model,(arch,flag) in MODELS.items():
        table = tables[model]
        need(sorted(table) == sorted([*extract.FUNCTIONS, "lemmas"]), model)
        lines.append(f"WP {model} {arch} {flag}")
        for fn,goals in sorted(table.items()):
            need(goals and all(g > 0 for g in goals.values()), model, fn)
            if fn == "lemmas":
                need(goals == {"lemma_bitand": 1, "lemma_masked": 1}, goals)
            n = sum(goals.values())
            init = sum(v for k,v in goals.items() if "_assert_rte_initialization" in k)
            rte = sum(v for k,v in goals.items() if "_assert_rte" in k)
            calls = sum(v for k,v in goals.items() if "_requires" in k)
            if fn in extract.CHORD:
                need(calls > 0 and any("_ensures" in k for k in goals), model, fn)
                # The fold wrapper only forwards pointers to checked calls.
                need(init > 0 or fn == "fold", "initialization checks", model, fn)
            lines.append(f"function {fn} {n} {init} {rte} {calls}")
            totals[model] += n
            for key,number in goals.items():
                observed.setdefault((fn,key),{})[model] = number
        lines.append(f"total {totals[model]}")
        context = [*extract.CHORD, "ch_add", "ch_sub", "ch_half", "ch_mont", "ch_norm",
                   "ch_act", "ch_valid"]
        names = []
        for warning in warnings[model]:
            match = re.match(r"Memory model hypotheses for function '(\w+)':", warning)
            need(match and r"\valid(c)" in warning, warning)
            names.append(match[1])
            lines.append(f"warning {model} {warning}")
        need(sorted(names) == sorted(context), "memory hypotheses", model, names)
    lines += ["multiplicities " + " ".join(MODELS)]
    for (fn,key), counts in sorted(observed.items()):
        lines.append(f"goal {fn} {key} " + " ".join(str(counts.get(m, 0)) for m in MODELS))
    lines += checks
    return lines


def inventory(header, lines):
    tables = {m:collections.defaultdict(dict) for m in MODELS}
    warnings = {m:[] for m in MODELS}
    checks = []
    for line in lines:
        if line.startswith("goal "):
            _, fn, key, *counts = line.split()
            need(len(counts)==len(MODELS) and re.fullmatch(r"\w+",key), line)
            for model,item in zip(MODELS,counts):
                n = int(item)
                if n:
                    group = tables[model][fn]
                    need(key not in group and n > 0, line)
                    group[key] = n
        elif line.startswith("warning "):
            _, model, text = line.split(" ", 2)
            warnings[model].append(text)
        elif line.startswith("CBMC ") and not line.startswith("CBMC unit "):
            checks.append(line)
    count = 0
    expected = [(mode,task) for mode in BUILDS for task in ("compare","digits")]
    need(len(checks) == len(expected)+2, "CBMC matrix")
    for line,(mode,task) in zip(checks,expected):
        match = re.fullmatch(rf"CBMC {mode} {task} ([1-9]\d*) [0-9a-f]{{64}}",line)
        need(match,line)
        count += int(match[1])
    need(checks[-2:] == ["CBMC rejected altered compare","CBMC rejected altered digits"],checks[-2:])
    need(lines == render(header, tables, warnings, checks), "inventory, hashes or goal counts")
    n = sum(sum(sum(fn.values()) for fn in table.values()) for table in tables.values())
    print(f"{n} WP goal instances, {len(expected)} CBMC runs with {count} properties, "
          "two expected CBMC rejections", file=sys.stderr)


def replay(root, header, wp, cb):
    setup(root,wp,cb)
    checks = [bmc(root,cb,model,task) for model in BUILDS for task in ("compare","digits")]
    checks.extend(bmc(root,cb,"LP64",task,True) for task in ("compare","digits"))
    tables, warnings = {}, {}
    for model in MODELS:
        tables[model], warnings[model] = solve(root, model, wp, extract.FUNCTIONS)
    return render(header, tables, warnings, checks)


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--inventory", action="store_true")
    group.add_argument("--emit", action="store_true")
    parser.add_argument("--work", type=Path)
    args = parser.parse_args()
    header, wp, cb = prepare()
    if args.inventory:
        need(not args.work, "inventory does not start solvers")
        inventory(header, RECORD.read_text().splitlines())
        return
    with tempfile.TemporaryDirectory() as tmp:
        if args.work:
            args.work.mkdir(exist_ok=False, parents=True)
        root = (args.work or Path(tmp)).resolve()
        lines = replay(root,header,wp,cb)
    inventory(header,lines)
    if args.emit:
        print("\n".join(lines))
    else:
        need(lines==RECORD.read_text().splitlines(), "fresh evidence differs from the record")
        print("Codec initialization replay matches.")


if __name__=="__main__":
    main()
