"""Cross-check recorded outputs. The independent replays are in replay.sh."""
from pathlib import Path
from collections import Counter
import hashlib
import os
import re
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assurance.helper_audit import decl, reported
from assurance.record_audit import check_records
from assurance import c_inputs, ledger

ROOT = Path(__file__).resolve().parent
V = ROOT / "c90/verification"
A = ROOT / "assurance"


def require(result, msg):
    if not result:
        raise ValueError(msg)


def proof_inventory():
    groups = [
        (A/"standalone/CHECKS.txt", [A/"standalone"]),
        (A/"fields/CHECKS.txt", [A/"fields"]),
        (A/"codec/CHECKS.txt", [A/"codec"]),
        (A/"sampling/CHECKS.txt", [A/"sampling"]),
        (A/"distributions/CHECKS.txt", [A/"distributions"]),
        (A/"spread-certificate/CHECKS.txt", [A/"spread-certificate"]),
        (V/"lanes/CHECKS.txt", [V/"lanes"]),
        (V/"keccak/CHECKS.txt", [V/"keccak"]),
        (V/"reads/CHECKS.txt", [V/"reads"]),
        (V/"reads/arguments/CHECKS.txt", [V/"reads/arguments"]),
        (V/"decision/CHECKS.txt", [V/"decision"]),
        (V/"action-links/CHECKS.txt", [V/"action-links"]),
        (V/"source-flow/CHECKS.txt", [V/"source-flow"]),
        (V/"tape-trace/CHECKS.txt", [V/"tape-trace"]),
        (V/"abscissa/CHECKS.txt", [V/"abscissa"]),
        (V/"stack-use/CHECKS.txt", [V/"stack-use"]),
        (V/"ranges/CHECKS.txt", [V/"ranges"]),
        (V/"radix/CHECKS.txt", [V/"radix"]),
        (V/"framing/CHECKS.txt", [V/"framing"]),
        (V/"geometry/CHECKS.txt", [V/"geometry"]),
        (V/"limbs/CHECKS.txt", [V/"limbs"]),
        (V/"zmod/CHECKS.txt", [V/"zmod"]),
        (V/"validation/CHECKS.txt", [V/"validation"]),
        (V/"checked-trace/CHECKS.txt", [V/"checked-trace"]),
        (V/"trace/CHECKS.txt", [V/"trace"]),
        (V/"control/checked.txt", [V/"control"]),
        (V/"arithmetic/CHECKS.txt", [V/"arithmetic"]),
        (V/"exchange/CHECKS.txt", [V/"exchange"]),
        (V/"binary/Branches.checked.txt", [V/"binary"]),
        (A/"formal/CHECKS.txt", [A/"formal"] + [
            V/name for name in "model completion projective stack visits extract".split()]),
    ]
    seen = set()
    commands = 0
    helpers = Counter()
    for log, dirs in groups:
        names = Counter()
        for directory in dirs:
            for src in directory.glob("*.lean"):
                require(src not in seen, src)
                seen.add(src)
                code = src.read_text()
                require(not re.search(r"(?m)^\s*(?:axiom|sorry|admit|native_decide)\b", code),src)
                names.update(reported.findall(code))
                for n in set(decl.findall(code)) - set(reported.findall(code)):
                    helpers[(str(src.relative_to(ROOT)),n)] += 1
        records = log.read_text()
        require("sorryAx" not in records and "error:" not in records,log)
        require("version 4.19.0" in records,log)
        rows = re.findall(r"(?m)^'([^']+)' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])$",records)
        require(rows, log)
        for name, axioms in rows:
            require(set(axioms.split(", ")) <= {"","propext","Quot.sound","Classical.choice"},name)
        actual = Counter(name.split(".")[-1] for name,_ in rows)
        missing = names - actual
        require(not missing, f"{log}: missing dependency reports for {missing}")
        commands += sum(names.values())
    files = set()
    for path, dirs, names in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d != ".lake"]
        files.update(Path(path)/f for f in names if f.endswith(".lean"))
    require(seen == files, "Unindexed Lean sources")
    print(f"{len(seen)} local Lean files, {commands} source dependency-report requests covered")
    actual_helpers = Counter()
    for model in ("std","mathlib"):
        data = (A/f"helpers-{model}.txt").read_text()
        require(f"Helper audit passed for {model}" in data,model)
        source = None
        for line in data.splitlines():
            if line.endswith(".lean"):
                source = line
            if line.startswith("'"):
                actual_helpers[(source,line.split("'")[1].split(".")[-1])] += 1
                match = re.fullmatch(r"'[^']+' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])",line)
                require(match and set((match[1] or "").split(", ")) <=
                        {"","propext","Quot.sound","Classical.choice"},line)
    require(actual_helpers==helpers,"Incomplete helper inventory")
    print(f"{sum(helpers.values())} additional helper reports checked")
    print("Dependency logs contain only propext, Quot.sound, Classical.choice or no axioms")


def execution_records():
    visits = V/"visits"
    transcript = (ROOT/"evidence/instrumented.txt").read_text()
    count = slots = batches = 0
    for label in (128,192,256):
        data = (visits/f"{label}.txt").read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        require(f"{label} action records {digest}" in transcript, label)
        for line in data.decode("ascii").splitlines():
            if line.startswith("round "):
                slots += len(line.split()[2])
            if line.startswith("end "):
                _,b,ok = line.split()
                require(ok == "1",label)
                batches += int(b)
                count += 1
    require((count,slots,batches)==(33,68508,4224),"Unexpected schedule")
    print(f"{count} recorded actions, {slots} visits, {batches} batches")
    for folder, script, expected in [(visits,"witness.py","Data.lean"),
                                      (V/"projective","derive.py","LadderCode.lean"),
                                      (V/"action-links","source.py","ActionSource.lean"),
                                      (V/"abscissa","source.py","ArraySource.lean")]:
        out = subprocess.check_output([sys.executable,"-B",script],cwd=folder)
        require(out==(folder/expected).read_bytes(), expected)
    print("Generated visits, ladder, validation and action sources match")
    eva = V/"eva"
    cases = set()
    for f in ("core.txt","group-hash.txt","wire.txt"):
        data = (eva/f).read_text()
        found = re.findall(r"(?m)^(128|192|256) (-[DU]CH_SMALL) (\w+)$",data)
        require(data.count("0 alarms generated")==len(found), f)
        require(not re.search(r"(?m)^\s*[1-9]\d* alarms? generated",data), f)
        cases.update(found)
    require(len(cases)==72,"Unexpected Eva case set")
    print("72 distinct zero-alarm Eva summaries")
    subprocess.run([sys.executable,"-IBS","audit.py"],cwd=V/"bmc",check=True)


if __name__ == "__main__":
    proof_inventory()
    sys.stdout.flush()
    execution_records()
    bounded = check_records()
    sys.stdout.flush()
    report = subprocess.check_output([sys.executable,"-IB","assurance/deep_audit.py"], text=True)
    print(report,end="")
    ledger.verify(report,bounded)
    inputs = c_inputs.check()
    c_inputs.controls()
    print(f"{inputs} C files and headers assigned to replay groups, four change controls rejected")
    print("Evidence consistency checks passed. Run replay.sh to repeat the verification.")
