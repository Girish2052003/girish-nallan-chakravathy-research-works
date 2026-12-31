"""Fresh solver replay, or read-only consistency check of the stored results."""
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
C90 = HERE.parents[1]
WP = os.environ.get("FRAMAC_WP", "frama-c")
CBMC = os.environ.get("CBMC", "cbmc")
CC = os.environ.get("CC", "gcc")
TOOLCHAIN = "Frama-C 25.0-beta (Manganese), WP with Qed and CVC4 1.8, CBMC 6.11.0"
ARCHS = {"LP64": "x86_64", "ILP32": "x86_32", "LP64-small": "x86_64"}
PROFILES = (0, 128, 192, 256)
GOALS = {"init": 214, "volatile": 26, "selection": 66, "sampler": 179}
SOURCES = ("../../chord.c", "../../chord.h", "../../internal.h", "bits.c",
           "contracts.acsl", "initialization.acsl", "extract.py", "run.py", "check.sh")
GENERATED = ("selected.inc", "selection.c", "volatile.c", "sampler.c", "init.c")


def check(ok, *msg):
    if not ok:
        raise ValueError(" ".join(map(str, msg)))


def execute(cwd, args, expected=0):
    proc = subprocess.run(args, cwd=cwd, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True)
    check(proc.returncode == expected, args[0], proc.returncode, proc.stdout[-6000:])
    return proc.stdout


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def generate(d):
    execute(d, [sys.executable, "-IBS", HERE/"extract.py", d])
    return [TOOLCHAIN] + [f"{digest(HERE/name)}  {name}" for name in SOURCES] + [
        f"{digest(d/name)}  generated/{name}" for name in GENERATED]


def wp(d, abi, case):
    # All obligations are requested. The dynamic call is restricted by a
    # checked calls clause and a concrete callback contract. Manganese lacks
    # WP support for the separate RTE \valid_function primitive.
    cpp = "-I"+str(C90) + (" -DCH_SMALL" if abi=="LP64-small" else "")
    args = [WP, "-machdep", ARCHS[abi], "-cpp-extra-args="+cpp, "-wp", "-wp-rte",
            "-wp-check-memory-model", "-wp-par", "1", "-wp-prover", "cvc4",
            "-wp-timeout", "18", "-wp-cache", "none", "-wp-no-cache-env",
            "-wp-report-json", case+".json"]
    if case in ("sampler","init"):
        args += ["-rte-no-pointer-call"]
    if case == "init":
        args += ["-inline-calls", "below", "-remove-inlined", "below",
                 "-rte-initialized", "pick,keep,draw_message"]
    args += ["-wp-no-volatile" if case in ("selection", "init") else "-wp-volatile", case+".c"]
    print(f"WP {abi} {case}", file=sys.stderr, flush=True)
    log = execute(d, args)
    totals = json.loads((d/(case+".json")).read_text())["wp:global"]["wp:main"]
    n = GOALS[case]
    lines = re.findall(r"^\[wp\] \[(Qed|CVC4 1\.8)\] Goal (\S+) : Valid\b", log, re.M)
    summary = re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", log, re.M)
    check(len(lines) == n and totals["valid"] == totals["total"] == n
          and summary == [(str(n), str(n))], abi, case, log)
    warnings = re.findall(r"^\[(?:wp|kernel:inline)\] .*?Warning:\s*([^\n]+)", log, re.M)
    check(len(warnings) == log.count("Warning:"), log)
    names = sorted((goal, prover) for prover, goal in lines)
    # No time measurements or temporary paths in the published comparison.
    return ([f"WP {abi} {case} {n} valid"] +
            ["warning "+item for item in sorted(warnings)] +
            [f"valid {goal} {prover}" for goal, prover in names])


def bmc(d, abi, profile, mode, control=False):
    arch = ["--arch", "x86_64", "--LP64"] if abi != "ILP32" else ["--arch", "i386", "--ILP32"]
    headers = os.environ.get("I386_HEADERS")
    if abi == "ILP32" and headers:
        arch += ["-I"+headers, "-I/usr/include/x86_64-linux-gnu"]
    function = "scalar_case" if mode == "scalar" else "exponent_case"
    opts = ["-DPROFILE="+str(profile), "-DEXPANDED" if mode == "expanded" else "-DKEYGEN",
            "-I"+str(d), str(HERE/"bits.c")]
    if abi == "LP64-small":
        opts.insert(0,"-DCH_SMALL")
    execute(d, [CC, "-std=c90", "-pedantic-errors", "-Wall", "-Wextra", "-Werror",
                "-fsyntax-only"] + opts)
    args = ([CBMC] + arch + opts +
            ["--function", function, "--unwind", "180", "--unwinding-assertions",
             "--bounds-check", "--pointer-check", "--pointer-overflow-check",
             "--signed-overflow-check", "--div-by-zero-check", "--undefined-shift-check",
             "--drop-unused-functions", "--slice-formula"])
    log = execute(d, args, 10 if control else 0)
    if control:
        check("VERIFICATION FAILED" in log and re.search(
            r"^\["+function+r"\.assertion\.\d+\].* :?\s*FAILURE", log, re.M), log[-3000:])
        return f"Negative control {mode} rejected"
    n = 67 if mode == "scalar" else 56
    check(re.search(rf"^\*\* 0 of {n} failed\b", log, re.M) and
          re.search("^VERIFICATION SUCCESSFUL$", log, re.M), abi, profile, mode, log[-3000:])
    return f"CBMC {abi} {profile} {mode} {n} valid"


def cases():
    for abi in ARCHS:
        yield abi, 0, "scalar"
        for profile in PROFILES:
            for mode in ("secret", "expanded"):
                yield abi, profile, mode


def replay(d, prefix):
    check(execute(d, [WP, "-version"]).strip() == "25.0-beta (Manganese)", "Frama-C version")
    check("CVC4 1.8" in execute(d, [WP, "-wp-detect"]), "CVC4 not configured")
    check(execute(d, [CBMC, "--version"]).startswith("6.11.0"), "CBMC version")
    rows = list(prefix)
    for abi in ARCHS:
        for case in GOALS:
            rows += wp(d, abi, case)
    print("CBMC byte laws and secret and expanded tapes", file=sys.stderr, flush=True)
    for abi, profile, mode in cases():
        rows.append(bmc(d, abi, profile, mode))
    inc = d/"selected.inc"
    raw = inc.read_text()
    for mode, old, new in (("scalar", "mask = 0UL -", "mask = 0UL +"),
                           ("expanded", "(int)v - 8", "(int)v - 7")):
        check(old in raw, "control does not match", mode)
        inc.write_text(raw.replace(old,new,1))
        rows.append(bmc(d, "LP64", 0, mode, control=True))
        inc.write_text(raw)
    return rows


def inventory(rows, prefix):
    check(rows[:len(prefix)] == prefix, "reviewed input or tool record differs")
    pos = len(prefix)
    for abi in ARCHS:
        for case, n in GOALS.items():
            check(rows[pos] == f"WP {abi} {case} {n} valid", abi, case, "summary")
            pos += 1
            while rows[pos].startswith("warning "):
                pos += 1
            goals = []
            for row in rows[pos:pos+n]:
                m = re.fullmatch(r"valid (typed_\w+) (Qed|CVC4 1\.8)", row)
                check(m, row)
                goals.append(m[1])
            counts = collections.Counter(goals)
            if case == "sampler":
                check("typed_lemma_winner" in counts and "typed_lemma_witness_at" in counts,
                      "comparison lemmas missing")
                # With -wp-check-memory-model the calls target occurs twice.
                check(any("call_point_provider" in k and v==2 for k,v in counts.items()),
                      "callback target missing")
            check(len(counts) == n - int(case=="sampler"), "unexpected duplicate", abi, case)
            pos += n
    tail = [f"CBMC {a} {p} {m} {67 if m=='scalar' else 56} valid" for a,p,m in cases()]
    tail += ["Negative control scalar rejected", "Negative control expanded rejected"]
    check(rows[pos:] == tail, "CBMC or control mismatch")
    bmc_total = sum(67 if m=="scalar" else 56 for a,p,m in cases())
    return (f"{sum(GOALS.values())*len(ARCHS)} WP goals, {len(tail)-2} CBMC cases, "
            f"{bmc_total} property instances, 2 controls")


def main(args):
    check(args in ([], ["--inventory"], ["--emit"]), "expected --inventory or --emit or no arguments")
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        prefix = generate(d)
        record = HERE/"RESULTS.txt"
        if args == ["--inventory"]:
            print("Sampler records match inputs,", inventory(record.read_text().splitlines(), prefix))
            return
        rows = replay(d, prefix)
        summary = inventory(rows, prefix)
        if args == ["--emit"]:
            print("\n".join(rows))
            return
        expected = record.read_text().splitlines()
        check(rows == expected, "\n".join(difflib.unified_diff(expected, rows, lineterm="")))
        print("Fresh sampler replay matched,", summary)


if __name__ == "__main__":
    main(sys.argv[1:])
