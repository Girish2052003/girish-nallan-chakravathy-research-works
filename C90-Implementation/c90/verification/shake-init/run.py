"""Fresh proof runs and a separate read-only record check."""
import argparse
import collections
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import instrument
from instrument import C90, check

WP = os.environ.get("FRAMAC_WP", "frama-c")
CBMC = os.environ.get("CBMC", "cbmc")
CC = os.environ.get("CC", "gcc")
MODELS = {
    "lp64": ("x86_64", "-UCH_SMALL"),
    "ilp32": ("x86_32", "-UCH_SMALL"),
    "short": ("x86_64", "-DCH_SMALL"),
    "int16": ("x86_16", "-UCH_SMALL"),
}
UNITS = {
    "state": ("permute,wipe_bytes,ch_shake,absorb,half_at", "rotate,xor_lane"),
    # ch_bits is independently checked. The frame call uses any result
    # satisfying its initialized-width bound. The CBMC point calls below
    # run ch_bits and the serializer directly.
    "frame": ("ch_param,ch_write,ch_bits", "observed_width"),
    "schedule": ("ch_shake,half_at", ""),
}
CALLS = {"point128":128, "point192":192, "point256":256}
OBJECTS = ("shake_objects", "point_objects", "point_width", *CALLS)
INPUTS = {
    "state": ("state.acsl", "lanes.acsl", "../../shake.c", "../../shake.h"),
    "frame": ("frame.acsl", "parameter.acsl", "../../point.c", "../../field.c",
              "../../shake.h", "../../internal.h", "../../chord.h"),
    "schedule": ("schedule.acsl", "events.acsl", "lanes.acsl", "../../shake.c", "../../shake.h"),
}
MIN_GOALS = {"state":400, "frame":260, "schedule":150}
CBMC_COUNTS = {"shake_objects":32, "point_objects":48, "point_width":42, **dict.fromkeys(CALLS,264)}
REQUIREMENTS = {
    "state": ["permute"],
    "schedule": ["absorb","ch_shake","permute"],
    "frame": ["ch_mont","ch_norm","ch_param"],
}
WITNESSES = {
    "state": ("absorb_ensures_low_slot", "absorb_ensures_high_slot", "ch_shake_ensures",
              "permute_loop_invariant_state_preserved", "permute_loop_invariant_placed_preserved",
              "permute_loop_invariant_scratch_preserved"),
    "frame": ("ch_bits_ensures_checked_width", "ch_param_assert_shape", "ch_param_assert_observed")
              + tuple("ch_param_"+suffix for suffix in (
        "ensures_initialized", "ensures_value", "assert_direct", "assert_unchanged",
        "assert_full", "assert_exact", "assert_candidate", "assert_dimensions")),
    "schedule": tuple("ch_shake_"+suffix for suffix in (
        "ensures_absorb_count", "ensures_squeeze_count", "ensures_exact", "ensures_consumed",
        "ensures_produced", "loop_invariant_done_preserved", "assert_final_probe",
        "assert_round_id", "assert_offset_id")),
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def execute(argv, cwd, out=None, expected=0):
    if out:
        with (cwd/out).open("w") as stream:
            child = subprocess.run(argv, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT)
        output = (cwd/out).read_text()
    else:
        child = subprocess.run(argv, cwd=cwd, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, text=True)
        output = child.stdout
    check(child.returncode == expected, argv[0], child.returncode, output[-2500:])
    return output


def jobs():
    for model in MODELS:
        for unit in (*UNITS, *OBJECTS):
            if model == "short" and unit in ("state", "schedule", "shake_objects"):
                continue
            if model == "int16" and unit in OBJECTS:
                continue
            yield model, unit


def wp_args(model, unit):
    mach, flag = MODELS[model]
    functions, inline = UNITS[unit]
    args = ["-machdep", mach, "-cpp-extra-args=-I@C90@ "+flag, "-wp", "-wp-rte",
            "-wp-volatile", "-wp-prover", "qed,cvc4,z3", "-wp-par", "1",
            "-wp-timeout", "18", "-wp-check-memory-model", "-wp-cache", "none",
            "-wp-no-cache-env", "-wp-report-json", "result.json"]
    if unit == "frame":
        # Separate context object in the caller. Check and retain all generated
        # validity and separation requirements, including at the call sites.
        args += ["-wp-ref-vars", "c"]
    if unit == "schedule":
        args += ["-wp-no-simplify-is-cint"]
    if inline:
        args += ["-inline-calls", inline, "-remove-inlined", inline]
    return args + ["-rte-initialized", functions, "entry.c"]


def cbmc_args(model, unit):
    flags = ["--arch", "i386", "--ILP32"] if model == "ilp32" else ["--arch", "x86_64", "--LP64"]
    if model=="short":
        flags += ["-DCH_SMALL"]
    if unit in CALLS:
        return flags + [f"-DPROFILE={CALLS[unit]}", "@HERE@/point-call.c", "--function",
                        "point_call", "--unwind", "148", "--unwinding-assertions",
                        "--bounds-check", "--pointer-check", "--pointer-overflow-check",
                        "--signed-overflow-check", "--div-by-zero-check",
                        "--undefined-shift-check", "--drop-unused-functions", "--slice-formula"]
    return flags + ["@HERE@/objects.c", "--function", unit,
                    "--unwind", "66" if unit=="point_width" else "401", "--unwinding-assertions", "--bounds-check",
                    "--pointer-check", "--pointer-overflow-check", "--signed-overflow-check",
                    "--unsigned-overflow-check", "--div-by-zero-check",
                    "--undefined-shift-check", "--drop-unused-functions", "--slice-formula"]


def header(model, unit, source=None):
    output = [model+" "+unit]
    if unit in UNITS:
        inputs = ("instrument.py",)+INPUTS[unit]
        check(not re.search(r"\b(?:assumes|axiom|admit|admitted|admit_check)\b",source),
              "unexpected proof directive", unit)
        output += ["Frama-C 25.0-beta (Manganese), WP with Qed, CVC4 1.8 and Z3 4.13.3",
                   " ".join(wp_args(model, unit)), digest(source.encode("ascii"))+"  entry.c"]
    else:
        inputs = ("objects.c", "../../field.c", "../../internal.h", "../../chord.h",
                  "../../shake.c", "../../shake.h")
        if unit in CALLS:
            inputs = ("point-call.c", "../../point.c", *inputs[1:])
        if unit=="point_width":
            inputs += ("../../point.c",)
            for pattern in (r"^ +len = .*;$", r"^ +raw\[0\] &= .*;$"):
                original = re.findall(pattern, (C90/"point.c").read_text(), re.M)
                harness = re.findall(pattern, (HERE/"objects.c").read_text(), re.M)
                check(len(original)==len(harness)==1 and original[0].strip()==harness[0].strip(),
                      "point statement mismatch", pattern)
        output += ["CBMC 6.11.0", " ".join(cbmc_args(model, unit))]
    return output + [digest((HERE/path).read_bytes())+"  "+path for path in inputs]


def check_wp(model, unit, directory, source):
    (directory/"entry.c").write_text(source, encoding="ascii")
    args = [s.replace("@C90@", str(C90)) for s in wp_args(model, unit)]
    log = execute([WP]+args, directory, "log")
    totals = json.loads((directory/"result.json").read_text())["wp:global"]["wp:main"]
    n = totals["total"]
    lines = re.findall(r"^\[wp\] \[(?:Qed|CVC4 1\.8|Z3 4\.13\.3)\] Goal (\S+) : Valid\b", log, re.M)
    summary = re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", log, re.M)
    scheduled = re.findall(r"^\[wp\] (\d+) goals scheduled\b", log, re.M)
    failures = [line for line in log.splitlines() if re.search(r"Unknown|Timeout|Failed|Error", line)]
    check(not failures and totals.get("valid",0)==n==len(lines)
          and summary==[(str(n),str(n))] and scheduled==[str(n)],
          failures[:30], summary, scheduled, len(lines), totals)
    warnings = re.findall(r"(?m)^\[.*?\].*?Warning:\s*\n((?:  .*\n)+)",log)
    check(len(warnings)==log.count("Warning:") and all("Memory model hypotheses for function" in w
          for w in warnings), "unclassified WP warning", warnings)
    return (["requires "+" ".join(w.split()) for w in sorted(warnings)]
            + ["valid "+str(n)] + sorted(lines))


def check_objects(model, unit, directory):
    case = [f"-DPROFILE={CALLS[unit]}", str(HERE/"point-call.c")] if unit in CALLS else [str(HERE/"objects.c")]
    execute([CC, "-std=c90", "-pedantic-errors", "-Wall", "-Wextra", "-Werror",
             "-fsyntax-only", MODELS[model][1], *case], directory)
    flags = [s.replace("@HERE@", str(HERE)) for s in cbmc_args(model, unit)]
    if model=="ilp32" and os.environ.get("I386_HEADERS"):
        flags += ["-I"+os.environ["I386_HEADERS"], "-I/usr/include/x86_64-linux-gnu"]
    log = execute([CBMC]+flags, directory, "log")
    summaries = re.findall(r"^\*\* 0 of (\d+) failed\b", log, re.M)
    check(len(summaries)==1 and re.search("^VERIFICATION SUCCESSFUL$", log, re.M), log[-1500:])
    result = ["valid "+summaries[0]]
    if unit=="point192":
        negative = execute([CBMC, "-DWRONG_LENGTH", *flags], directory, "wrong-length.log", 10)
        failures = [line for line in negative.splitlines() if line.endswith("FAILURE")]
        check(len(failures)==1 and "incorrect folded width" in failures[0]
              and "VERIFICATION FAILED" in negative and "** 1 of 265 failed" in negative,
              negative[-2000:])
        result += ["negative -DWRONG_LENGTH rejected 97 bytes"]
    return result


def inventory(unit, lines):
    lines = list(lines)
    requirements = []
    while lines and lines[0].startswith("requires Memory model hypotheses for function"):
        requirements.append(lines.pop(0).split("'")[1])
    check(sorted(requirements)==REQUIREMENTS.get(unit,[]), unit, requirements)
    check(lines and re.fullmatch("valid [1-9][0-9]*", lines[0]), unit, "missing count")
    n = int(lines.pop(0).split()[1])
    if unit in UNITS:
        check(n==len(lines)==len(set(lines)) and n>=MIN_GOALS[unit] and lines==sorted(lines),
              unit, "WP count",n,len(lines),len(set(lines)))
        check(all(re.fullmatch(r"typed_\w+",name) for name in lines), unit, "invalid goal name")
        for key in WITNESSES[unit]:
            check("typed_"+key in lines, unit, "missing proof", key)
        for f in UNITS[unit][0].split(","):
            if f=="ch_write":
                # Single delegation to the external serializer contract.
                for post in ("retained","retained_init","sent_init","sent_value"):
                    check("typed_ch_write_ensures_"+post in lines, unit, post)
                continue
            if f=="half_at":
                # Address computation alone does not read the selected field.
                check("typed_half_at_ensures_3" in lines, unit, "missing pointed-to initialization")
                continue
            check(any(x.startswith("typed_"+f+"_assert_rte_initialization") for x in lines),
                  unit, f, "no initialization checks")
        if unit=="state":
            check(all("typed_permute_assert_cell%02d"%j in lines for j in range(25)) and
                  "typed_lemma_bound" in lines and "typed_permute_assert_hit" in lines,
                  "missing permutation checks")
        return n, sum("_assert_rte_initialization" in x for x in lines)
    if unit=="point192":
        check(lines == ["negative -DWRONG_LENGTH rejected 97 bytes"], unit, "missing control")
        lines = []
    check(not lines and n==CBMC_COUNTS[unit], unit, "CBMC count")
    return n, 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", choices=MODELS, action="append")
    parser.add_argument("--unit", choices=(*UNITS, *OBJECTS), action="append")
    parser.add_argument("--work", type=Path, help="keep raw logs and inputs in a new directory")
    out = parser.add_mutually_exclusive_group()
    out.add_argument("--inventory", action="store_true", help="inspect the records without provers")
    out.add_argument("--record", type=Path, help="write new results to a separate directory")
    args = parser.parse_args()
    selected = [(m,u) for m,u in jobs() if (not args.model or m in args.model)
                and (not args.unit or u in args.unit)]
    check(selected, "no matching cases")
    if args.inventory and not args.unit and not args.model:
        expected = {m+"-"+u+".txt" for m,u in selected}
        found = {p.name for p in (HERE/"results").iterdir()}
        check(found==expected, "result set differs", sorted(found ^ expected))
    cases = {u for _,u in selected}
    sources = {"state":instrument.shake, "frame":instrument.point, "schedule":instrument.series}
    if args.record:
        check(args.record.resolve() != (HERE/"results").resolve(), "choose a separate directory")
        args.record.mkdir(parents=True, exist_ok=True)
    if args.work:
        args.work.mkdir(parents=True, exist_ok=False)
    totals = collections.Counter()
    with tempfile.TemporaryDirectory() as work:
        root = args.work or Path(work)
        if not args.inventory:
            if cases & UNITS.keys():
                check(execute([WP,"-version"],root).strip()=="25.0-beta (Manganese)", "Frama-C version")
                detect = execute([WP,"-wp-detect"],root)
                check("CVC4 1.8" in detect and "Z3 4.13.3" in detect, detect)
            if cases & set(OBJECTS):
                check(execute([CBMC,"--version"],root).startswith("6.11.0"), "CBMC version")
        for model, unit in selected:
            name = model+"-"+unit
            published = HERE/"results"/(name+".txt")
            source = sources[unit]() if unit in UNITS else None
            prefix = header(model,unit,source)
            if args.inventory:
                record = published.read_text().splitlines()
                check(record[:len(prefix)]==prefix, "stale inputs",name)
                lines = record[len(prefix):]
            else:
                print("Checking", name, flush=True)
                d = root/name
                d.mkdir()
                lines = check_wp(model,unit,d,source) if unit in UNITS else check_objects(model,unit,d)
            n, reads = inventory(unit,lines)
            totals["WP" if unit in UNITS else "CBMC"] += n
            totals["initialization"] += reads
            if unit=="point192":
                totals["negative_controls"] += 1
            result = "\n".join(prefix+lines)+"\n"
            if args.record:
                (args.record/published.name).write_text(result)
            else:
                diff = list(difflib.unified_diff(published.read_text().splitlines(), result.splitlines()))
                check(not diff, name, "\n".join(diff[:25]))
            if unit in UNITS:
                print(name,n,"including",reads,"WP initialization checks",flush=True)
            else:
                print(name,n,"CBMC properties",flush=True)
    action = "Record inspection only" if args.inventory else "Fresh solver runs"
    print(action, dict(totals))


if __name__ == "__main__":
    main()
