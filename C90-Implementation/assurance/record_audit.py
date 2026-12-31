"""Check source hashes and the exact matrix of recorded verification jobs.

This offline consistency check runs no solver and authenticates no author.
Use replay.sh for fresh proofs, model checking and experiments.
"""
from pathlib import Path
from itertools import product
import hashlib
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
C = ROOT / "c90"
V = C / "verification"
ARCH = ("LP64", "ILP32")
PROFILES = ("128", "192", "256")
SUCCESS = "VERIFICATION SUCCESSFUL"


def require(ok, detail):
    if not ok:
        raise ValueError(f"Evidence mismatch: {detail}")


def check_sums(directory, data, generated=None):
    rows = re.findall(r"^([0-9a-f]{64})  (\S+)$", data, re.M)
    require(rows, directory)
    for digest, path in rows:
        if path == generated:
            content = subprocess.check_output([sys.executable, "-IBS", "extract.py"], cwd=directory)
        else:
            content = (directory / path).read_bytes()
        require(hashlib.sha256(content).hexdigest() == digest, directory / path)
    if generated:
        require(sum(p == generated for _, p in rows) == 1, generated)


def script_proofs():
    folder = ROOT / "assurance/easycrypt"
    source = "\n".join((folder / f).read_text() for f in ["Chord.ec", "TwoStage.ec", "Failure.ec"])
    report = (folder / "CHECKS.txt").read_text()
    check_sums(folder, report)
    lemmas = re.findall(r"^lemma (\w+)\b", source, re.M)
    require(len(set(lemmas)) == len(lemmas) == source.count("qed.") == 42, lemmas)
    require(not re.search(r"\b(?:admit|axiom|abort|realize|admitted)\b", source), "EasyCrypt")
    require(report.splitlines()[4:] == ["verified " + x for x in lemmas] +
            ["False lemma rejected in separate negative control.", "Proof replay completed."],
            "EasyCrypt replay markers")
    print(f"{len(lemmas)} EasyCrypt lemma records and one rejected false statement")


def batch_words(*columns):
    return [" ".join(parts) for parts in product(*columns)]


def brief(file, tags, generated=None):
    data = file.read_text()
    check_sums(file.parent, data, generated)
    found = re.findall(r"^(.+)\n\*\* 0 of ([1-9]\d*) failed \(1 iterations\)\nVERIFICATION SUCCESSFUL$",
                       data, re.M)
    require(data.count(" failed (") == data.count(SUCCESS) == len(tags) == len(found), file)
    require("VERIFICATION FAILED" not in data and [k for k, _ in found] == tags, file)
    return len(found), sum(int(n) for _, n in found)


def tabulated(folder, table, files, count, properties):
    rows = (folder / table).read_text().splitlines()[1:]
    raw = "".join((folder / f).read_text() for f in files)
    parts = raw.split("\n### ")[1:]
    require(len(set(rows)) == len(rows) == count == len(parts), table)
    total = 0
    for row, block in zip(rows, parts):
        tag, n, status = row.rsplit("\t", 2)
        require(status == "PASS" and block.startswith(tag + "\n"), row)
        require("VERIFICATION FAILED" not in block and ": FAILURE" not in block, row)
        require(block.count(SUCCESS) == 1 and f"** 0 of {n} failed (" in block, row)
        total += int(n)
    if properties is not None:
        require(total == properties, table)
    return count, total


def bounded_checks():
    # The batch parameter uses the full field, including the 777th bit.
    schedules=(V/"limbs/Schedules.lean").read_text()
    widths=[]
    for p in (128,192,256):
        values=[]
        for bits in (16,32):
            matches=re.findall(r"^theorem profile"+str(p)+"_"+str(bits)+r" : Profile [^\n]+\n (0x[0-9a-fA-F]+)$",schedules,re.M)
            require(len(matches)==1,(p,bits))
            values.append(int(matches[0],16))
        require(values[0]==values[1],p)
        n=(values[0].bit_length()+7)//8
        widths.append(f"param {p} {18+n} {n}")
    sponge = widths + [
              "G 128 220 93", "G 192 316 136", "G 256 412 178",
              "H 128 220 32", "H 192 316 32", "H 256 412 32",
              "edge folded-width 115 97", "edge empty 0 32", "edge short 135 135", "edge exact 136 136",
              "edge long 137 137", "edge none 136 0"]
    guards = []
    for arch in ("LP64", "LP64-small", "ILP32"):
        guards += batch_words([arch], ["production", "tiny-enabled"],
                              ["sizes", "generate", "send", "receive"], ["all"])
        guards += batch_words([arch], ["clear-bytes clear"],
                              "1 2 4 32 38 52 65 66 97 129 250 374 498".split())
    check_sums(V/"guards", (V/"guards/Reviewed.sha256").read_text())
    be = V/"big-endian"
    report = (be/"RESULTS.txt").read_text()
    check_sums(be, report)
    for model in batch_words(["native","s390x"],["32","16"]):
        for kind in ["production amalgamation matched","split tiny-enabled matched","exhaustive tiny field passed",
                     "tests/kat light passed","checked/test light passed","tape/test light passed"]:
            require(report.splitlines().count(f"{model} {kind}")==1,(model,kind))
    require(report.count("rejected altered tiny key")==6 and report.count("rejected reversed writer")==2,be)
    print("Native and emulated s390x transcripts, exhaustive tiny fields and 12 light suites agreed")
    totals = [
        brief(V/"big-endian/CBMC.txt",batch_words(["s390x","s390x-small"],
              "sizes tiny-sizes 0 1 2 4 32 38 52 65 66 97 98 129 130 131 132 133 194 250 258 374 498 499".split())),
        brief(V/"action-links/CBMC.txt", batch_words(["LP64","LP64-small","ILP32"],
              ["ratio","curve","pair","quotient","carriers","slot","ladder"]), "calls.inc"),
        brief(C/"checked/CBMC.txt", batch_words(ARCH,
              ["decaps unwind 34", "keygen unwind 197", "encaps unwind 532"])),
        brief(V/"keccak/ROUND.txt", batch_words(["SAT", "Z3"], ARCH)),
        brief(V/"keccak/SPONGE.txt", batch_words(ARCH, sponge)),
        brief(V/"dispatch/CHECKS.txt", batch_words(ARCH, PROFILES, ["generate", "send", "receive"]),
              "dispatch.inc"),
        brief(V/"decision/CBMC.txt", batch_words(ARCH, PROFILES, ["receiver", "sender", "honest"]),
              "decision.inc"),
        brief(V/"composition/PREFIX.txt", list(ARCH)),
        brief(V/"guards/CBMC.txt", guards, "guards.inc"),
        brief(V/"framing/CBMC.txt", batch_words(ARCH, PROFILES, ["write", "parse", "select", "sample"]),
              "frame.inc"),
    ]
    limbs = V/"limbs/results"
    zmod = V/"zmod/results"
    for folder in (limbs, zmod):
        check_sums(folder.parent, (folder/"sources.sha256").read_text())
    check_sums(limbs.parent, (limbs/"init.sha256").read_text())
    core = tabulated(limbs, "checks.tsv", ["1-LP64.txt", "2-ILP32.txt", "3-LP64-small.txt"], 352, None)
    init = tabulated(limbs, "init.tsv", ["init-properties.txt"], 24, None)
    require(core[1]+init[1] == 24062, "limb property counts")
    totals += [core, init, tabulated(zmod, "checks.tsv", ["properties.txt"], 15, 1158)]
    radix = V/"radix/results"
    for manifest in ("sources", "rows", "i386"):
        check_sums(radix.parent, (radix/(manifest+".sha256")).read_text())
    totals += [tabulated(radix, "checks.tsv", ["properties.txt"], 69, 4377),
               tabulated(radix, "rows.tsv", ["rows.txt"], 16, 96)]
    eva_rows = (radix/"i386.tsv").read_text().splitlines()[1:]
    raw = (radix/"i386.txt").read_text().split("\n### ")[1:]
    require(len(raw) == len(set(eva_rows)) == len(eva_rows) == 8, "radix Eva matrix")
    total = 0
    for row, block in zip(eva_rows, raw):
        tag, n, status = row.rsplit("\t", 2)
        require(status == "PASS" and block.startswith(tag + "\n"), row)
        require("0 alarms generated by the analysis." in block and "eva:alarm" not in block, row)
        require("100% of the logical properties reached have been proven." in block, row)
        require("Preconditions " + n + " valid 0 unknown 0 invalid " + n + " total"
                in " ".join(block.split()), row)
        total += int(n)
    require(total == 44, "radix preconditions")
    print(f"{len(raw)} additional zero-alarm i386 radix summaries, {total} valid preconditions")
    jobs, props = map(sum, zip(*totals))
    print(f"{jobs} additional CBMC analyses, {props} property instances")
    return jobs,props


def eva(file, tags, end):
    rows = file.read_text().splitlines()
    require(rows[0] == "25.0-beta (Manganese)" and rows[-1] == end, file)
    blocks = {}
    for line in rows[1:-1]:
        if line.startswith(" "):
            require(blocks, file)
            blocks[key].append(line.strip())
        else:
            key = line
            require(key in tags and key not in blocks, key)
            blocks[key] = []
    require(set(blocks) == set(tags), file)
    seen = 0
    for key, block in blocks.items():
        require(block.count("0 alarms generated by the analysis.") == 1, key)
        for label in ("Assertions", "Preconditions"):
            fields = [line.split() for line in block if line.startswith(label)]
            require(len(fields) == 1, (key, label))
            n = fields[0][1]
            require(int(n) > 0 and fields[0] ==
                    [label, n, "valid", "0", "unknown", "0", "invalid", n, "total"], key)
            seen += int(n)
    return seen


def composition():
    models = ("native", "small", "i386")
    api = batch_words(PROFILES, models, ["dimensions", "generation", "receiving", "sending"])
    group = batch_words(models, ["75", "104", "131"], ["subtree", "validation", "schedule"])
    group += batch_words(models, ["131"], ["ladder", "images", "candidate"])
    root = V / "composition"
    a = eva(root/"API.txt", api, "All selected API analyses completed without alarms.")
    b = eva(root/"GROUP.txt", group, "All selected action analyses completed without alarms.")
    print(f"{len(api)+len(group)} additional zero-alarm Eva summaries, {a+b} valid reached properties")


def write_ranges():
    folder = V / "ranges"
    check_sums(folder, (folder / "Reviewed.sha256").read_text())
    log = (folder / "Report.txt").read_text()
    counts = {"Coverage": 232, "Remaining": 0, "Bands": 1276, "HelperBounds": 132,
              "Setup": 6, "Transfers": 114, "Slices": 520}
    for name, count in counts.items():
        path = folder / (name + ".tsv")
        require(path.name + " " + hashlib.sha256(path.read_bytes()).hexdigest()
                in log.splitlines(), path)
        require(len(path.read_text().splitlines()) == count + 1, path)
    source = (V/"trace/Ranges.tsv").read_text().splitlines()[1:]
    covered = (folder/"Coverage.tsv").read_text().splitlines()[1:]
    def keys(rows):
        return [tuple(line.split("\t")[:4]) for line in rows]
    require(len(source) == len(set(keys(source))) == 232, "trace ranges")
    require(sorted(keys(source)) == sorted(keys(covered)), "optimized write coverage")
    names = {line.split("\t")[-1] for line in covered}
    records = (folder/"CHECKS.txt").read_text()
    for name in names:
        require("." + name + "' " in records, name)
    print(f"{len(covered)} optimized write entries matched to {len(names)} range theorems")


def stack_use():
    folder = V / "stack-use"
    check_sums(folder, (folder / "Reviewed.sha256").read_text())
    check_sums(folder, (folder / "Report.txt").read_text())
    rows = (folder/"Sites.tsv").read_text().splitlines()[1:]
    require(len(rows) == len(set(rows)) == 751, "stack records")
    for mode, expected in (("32", 375), ("16", 376)):
        entries = [r.split("\t") for r in rows if r.startswith(mode+"\t")]
        require(len(entries) == expected, mode)
        require(len({r[1] for r in entries if r[3] == "local"}) == 48, mode)
        require([r[5] for r in entries if r[1] == r[4]] == ["544", "544"], mode)
    print(f"{len(rows)} stack site records for 12 conditional API bounds")


def packages():
    a, b = [(ROOT/f"evidence/packages-{cc}.txt").read_text().splitlines()
            for cc in ("gcc", "clang")]
    require("14.2.0" in a[0] and "19.1.7" in b[0] and a[2:] == b[2:], "C90 build comparisons")
    require("bounded public function names agree" in a and "checked public function names agree" in a
            and "tape public function names agree" in a
            and a[-1] == "Archive and single-file checks completed.", "C90 archives")
    for script, file in [("amalgamate.sh", "chord_bounded.c"),
                         ("checked/amalgamate.sh", "chord_checked.c"),
                         ("tape/amalgamate.sh", "chord_tape.c")]:
        require(subprocess.check_output(["sh", script], cwd=C) == (C/"single"/file).read_bytes(), file)
    print("All three single-file builds regenerated, GCC and Clang package test results agree")


def executions():
    evidence = ROOT / "evidence"
    baseline = (evidence/"full-size.txt").read_text().splitlines()
    expected = []
    for profile in PROFILES:
        expected += [
            f"Profile {profile} lengths, invalid encodings, entropy failure and clearing passed",
            f"Profile {profile} key generation, ciphertext, sender and recipient key matched",
        ]
    require(expected == baseline, "baseline production exchanges")
    modes = ("asan", "small", "i386")
    for mode in modes:
        results = (evidence / f"{mode}-full.txt").read_text().splitlines()
        require(len(results) == 9 and results[3:] == baseline, mode)
    checked = (C/"checked/FULL.txt").read_bytes()
    require((evidence/"clang-checked.txt").read_bytes() == checked, "GCC and Clang checked fixtures")
    require(checked.count(b"last-candidate exchange and zero tails passed") == 4, "last candidates")
    marked_profiles = ("0", *PROFILES)
    for profile in marked_profiles:
        report = (evidence / f"memcheck-checked-{profile}.txt").read_text().splitlines()
        require("14.2.0" in report[0] and report[1:] == [
            "valgrind-3.24.0", f"Profile {profile} checked key generation passed",
            f"Profile {profile} checked encapsulation passed",
            f"Profile {profile} checked decapsulation and key agreement passed",
            "Memcheck completed without a reported error"
        ], profile)
    print(f"{len(modes)} extended core records and Clang checked exchanges match, {len(marked_profiles)} checked Memcheck records")


def read_ranges():
    reads = V / "reads"
    calls = reads / "arguments"
    def rows(path):
        return [r.split("\t") for r in path.read_text().splitlines()[1:]]
    for folder in (reads, calls):
        check_sums(folder, (folder/"Reviewed.sha256").read_text())
        record = (folder/"Report.txt").read_text().splitlines()
        for file in folder.glob("*.tsv"):
            require(file.name + " " + hashlib.sha256(file.read_bytes()).hexdigest() in record, file)
    sites = rows(reads/"Loads.tsv")
    require(len(sites) == len({tuple(r[:3]) for r in sites}) == 2795, "distinct reads")
    skipped = {tuple(r[:3]) for r in sites if r[6] == "skipped"}
    require(len(skipped) == 22 and skipped == {tuple(r[:3]) for r in rows(reads/"Skipped.tsv")},
            "vector tails")
    graph = {(r[0],r[1],int(r[2],16),r[3],r[4]) for r in rows(V/"stack-use/Sites.tsv")
             if not r[1].startswith("ch_checked_") and r[4] not in ("-", "rng", "memcpy", "memset")}
    references = rows(calls/"Calls.tsv")
    require(len(graph) == len(references) == 592 and
            graph == {(r[0],r[1],int(r[2],16),r[3],r[4]) for r in references}, "cross-check calls")
    fixed, variable = rows(calls/"Passed.tsv"), rows(calls/"Variable.tsv")
    cases = rows(calls/"Cases.tsv")
    for mode, n in (("32", 1365), ("16", 1430)):
        for data, expected in ((sites,n), (fixed,730), (variable,66), (cases,523)):
            require(sum(r[0] == mode for r in data) == expected, ("read totals", mode))
    print(f"{len(sites)} read sites including {len(skipped)} excluded tails, "
          f"{len(graph)} call and tail sites agree with the stack analysis")


def check_records():
    script_proofs()
    bounded = bounded_checks()
    composition()
    write_ranges()
    stack_use()
    packages()
    executions()
    read_ranges()
    return bounded


if __name__ == "__main__":
    check_records()
