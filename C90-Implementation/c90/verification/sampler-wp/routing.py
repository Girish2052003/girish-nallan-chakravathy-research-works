"""Replay ch_encaps control and output semantics and the unpack range gate."""
import difflib
import json
import os
from pathlib import Path
import re
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import extract
from run import ARCHS, C90, WP, check, digest, execute

VERSION = "Frama-C 25.0-beta (Manganese), WP with Qed and CVC4 1.8"
FILES = ("../../chord.c", "../../chord.h", "../../internal.h", "extract.py",
         "contracts.acsl", "run.py", "receiver.acsl", "sender.acsl",
         "parser.acsl", "salt-byte.smt2", "routing.py", "check-routing.sh")
GOALS = {"sender": 131, "parser": 94}
CVC4 = os.environ.get("CVC4", "cvc4")
CONTROL = ["QF_BV promoted partial salt byte unsat", "Negative control inclusive upper limit sat"]


def partial_byte(d):
    check(execute(d, [CVC4, "--version"]).startswith("This is CVC4 version 1.8"), "CVC4 version")
    raw = (HERE / "salt-byte.smt2").read_text(encoding="ascii")
    check(raw.count("bvult promoted") == 1, "unexpected salt-byte assertion")
    for expression, expected in ((raw, "unsat"), (raw.replace("bvult promoted", "bvule promoted"), "sat")):
        (d/"byte.smt2").write_text(expression, encoding="ascii")
        got = execute(d, [CVC4, "--lang=smt2", "byte.smt2"]).strip()
        check(got == expected, "partial salt byte", got)
    return list(CONTROL)


def template(unit):
    text = (HERE / (unit+".acsl")).read_text(encoding="ascii")
    pair = re.findall(r"^typedef struct .*? pair;$", extract.SOURCE, re.M)
    check(len(pair) == 1 and text.count(pair[0]) == 1, "pair type mismatch")
    return text


def collect(unit, raw, original, specialized, inserts, count=1):
    """Make an explicit reversible change to a type-specific helper name."""
    check("/*@" not in raw and raw.count("{") == raw.count("}"), "unexpected C body")
    check(raw.count(original) == count and specialized not in raw, "helper sites differ")
    code = raw.replace(original, specialized)
    for anchor, note in inserts:
        check(code.count(anchor) == 1, "ambiguous insertion point", anchor)
        check(not re.sub(r"/\*@.*?\*/", "", note, flags=re.S).strip(), "non-ACSL text")
        code = code.replace(anchor, note+anchor)
    stripped = code
    for anchor, note in reversed(inserts):
        check(stripped.count(note+anchor) == 1, "reversal failed", anchor)
        stripped = stripped.replace(note+anchor, anchor)
    check(stripped.replace(specialized, original) == raw, "source bytes differ", unit)
    return code


def sampler_contract():
    """Import the same logical tape, call counter and verified contract."""
    p = extract.PRELUDE
    schedule = p[p.index("/*@ axiomatic Schedule"):p.index("/*@ predicate held")]
    provider = p[p.index("unsigned cursor;"):
                 p.index("/*@ requires 0 < n <= CH_M_MAX;\n    requires \\valid(dst")]
    draw = p[p.rindex("/*@ requires"):]
    signature = extract.function("draw_message").split("\n{", 1)[0]
    check("ensures output_x:" in draw and "cursor==256" in draw, "draw contract missing")
    return schedule + provider + draw + signature + ";\n"


def keep_contract():
    p = template("receiver")
    keep = p[p.index("/*@ requires 0 < n <= CH_CT_MAX;"):p.index("/*@ requires 0 < key_len")]
    leaf = extract.mask("keep", False)
    signature = extract.function("keep").split("\n{", 1)[0]
    contract = "/*@ "+leaf[leaf.index("    requires 0 < n"):leaf.index(signature)].lstrip()
    check(keep.strip() == contract+signature+";", "keep contract mismatch")
    return keep


def sender():
    p = template("sender").replace("@@SAMPLER@@", sampler_contract())
    p = p.replace("@@OUTPUT@@", extract.function("output").rstrip())
    p = p.replace("@@KEEP@@", keep_contract())
    check("@@" not in p, "unresolved template")
    src = extract.SOURCE
    check(src.count("\nint ch_encaps(") == 1, "expected one ch_encaps definition")
    start = src.index("\nint ch_encaps(")+1
    raw = src[start:src.index("\n}\n", start)+3]
    notes = []

    def before(anchor, text):
        notes.append((anchor, text+"\n"))

    before('    found =',r"""    /*@ assert inputs: invoked(ct_len,key_len,pk_len); */""")
    before('    if (found ==',r"""    /*@ assert first_bad: found==CH_RANDOM ==> failed; */
    /*@ assert none_bad: found!=CH_RANDOM ==> !failed; */
    /*@ assert random_iff: found==CH_RANDOM <==> cursor>0 && !okay(cursor-1); */""")
    before('    ok =',r"""    /*@ assert flag: found==0 || found==1; */
    /*@ assert no_candidate: found==0 ==> !selected; */
    /*@ assert first_good: found==1 ==> selected; */""")
    before('    keep(ct,',r"""    /*@ assert gate00: ok==0 && found==0 ==> (unsigned)(ok & found)==0; */
    /*@ assert gate01: ok==0 && found==1 ==> (unsigned)(ok & found)==0; */
    /*@ assert gate10: ok==1 && found==0 ==> (unsigned)(ok & found)==0; */
    /*@ assert gate11: ok==1 && found==1 ==> (unsigned)(ok & found)==1; */
    /*@ assert gate: (unsigned)(ok & found) == (ok==1 && found==1 ? 1:0); */""")
    before('    keep(key,',r"""    /*@ assert emitted: \forall integer j; 0<=j<ct_len ==>
           ct[j]==(ok==1 && found==1 ? (unsigned char)packet(j) : 0); */""")
    before('    return CH_RETRY*',r"""    /*@ assert released: \forall integer j; 0<=j<key_len ==>
           key[j]==(ok==1 && found==1 ? (unsigned char)secret(j) : 0); */
    /*@ assert arithmetic: CH_RETRY*(1-found)+CH_INTERNAL*found*(1-ok)==verdict(found,ok); */
    /*@ assert expanded: status(ct_len,key_len,pk_len,verdict(found,ok)); */""")

    return p+collect("ch_encaps", raw, "ch_clear(&m,", "wipe_pair(&m,", notes, count=2)


def parser():
    notes = []

    def before(anchor, text):
        notes.append((anchor, text+"\n"))

    before('    start =',r"""    /*@ assert routing: calls==3 && digits(&body->y,1) && digits(&body->x,2) && digits(v,3); */
    /*@ assert bytes: \forall integer j; 0<=j<len ==> tmp[j]==byte_at(3,j); */""")
    before('    bad = 0;',r"""    /*@ assert split: start==tail(len,c->salt_bits) && 0<=start<len; */""")
    before('    for (',r"""    /*@ loop invariant 0<=i<=start;
        loop invariant prefix: bad==0 <==> zeros(i);
        loop assigns bad,i;
        loop variant start-i; */""")
    before('bad |= tmp[i];',r"""/*@ assert extend: zeros(i+1) <==> zeros(i) && tmp[i]==0; */""")
    before('    if (c->salt_bits',r"""    /*@ assert tail_byte: tmp[start]==byte_at(3,start); */""")
    before('    if (bad)',r"""    /*@ assert range: bad==0 <==> fits(len,c->salt_bits); */""")

    return template("parser")+collect("unpack", extract.function("unpack"),
                                       "memcpy(tmp,", "copy_bytes(tmp,", notes)


def goals(d, abi, case):
    n = GOALS[case]
    print(f"WP {abi} {case}", file=sys.stderr, flush=True)
    cpp = "-I"+str(C90)+(" -DCH_SMALL" if abi=="LP64-small" else "")
    args = [WP, "-machdep", ARCHS[abi], "-cpp-extra-args="+cpp, "-wp", "-wp-rte",
            "-wp-check-memory-model", "-wp-volatile", "-wp-par", "1",
            "-wp-prover", "cvc4", "-wp-timeout", "18", "-wp-cache", "none",
            "-wp-no-cache-env", "-wp-report-json", case+".json", case+".c"]
    log = execute(d, args)
    totals = json.loads((d/(case+".json")).read_text())["wp:global"]["wp:main"]
    lines = re.findall(r"^\[wp\] \[(Qed|CVC4 1\.8)\] Goal (\S+) : Valid\b", log, re.M)
    summary = re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", log, re.M)
    check(len(lines) == n and totals["valid"] == totals["total"] == n
          and summary == [(str(n), str(n))], abi, case, log)
    warnings = re.findall(r"^\[wp\] .*?Warning:\s*([^\n]+)", log, re.M)
    check(len(warnings) == log.count("Warning:"), log)
    return ([f"WP {abi} {case} {n} valid"] + sorted("warning "+x for x in warnings)
            + sorted(f"valid {goal} {prover}" for prover, goal in lines))


def inventory(rows, prefix):
    check(rows[:len(prefix)] == prefix, "routing input or tool record differs")
    pos = len(prefix)
    for abi in ARCHS:
        for unit, n in GOALS.items():
            check(rows[pos] == f"WP {abi} {unit} {n} valid", abi, unit, "summary")
            pos += 1
            while rows[pos].startswith("warning "):
                pos += 1
            names = set()
            for row in rows[pos:pos+n]:
                match = re.fullmatch(r"valid (typed_\w+) (Qed|CVC4 1\.8)", row)
                check(match, "unexpected WP entry", row)
                names.add(match[1])
            check(len(names) == n, "duplicate or missing WP entries")
            function = "ch_encaps" if unit=="sender" else "unpack"
            required = (("exact", "random_iff", "reached", "first_failure", "all_calls",
                         "wrong_key", "wrong_ct", "key_bytes", "ct_bytes") if unit=="sender"
                        else ("routed", "tested", "exact", "boolean"))
            for suffix in required:
                check(f"typed_{function}_ensures_{suffix}" in names, "missing postcondition", suffix)
            pos += n
    check(rows[pos:] == CONTROL, "unexpected bit-vector or control record")
    return f"{sum(GOALS.values())*len(ARCHS)} routing WP goals, 1 bit-vector identity and 1 control"


def main(args):
    check(args in ([], ["--inventory"], ["--emit"]), "expected --inventory or --emit or no arguments")
    record = HERE/"ROUTING.txt"
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        prefix = [VERSION]+[f"{digest(HERE/name)}  {name}" for name in FILES]
        for case, generate in (("sender", sender), ("parser", parser)):
            unit = d/(case+".c")
            unit.write_bytes(generate().encode("ascii"))
            prefix.append(f"{digest(unit)}  generated/{case}.c")
        if args == ["--inventory"]:
            print("Routing records match inputs,", inventory(record.read_text().splitlines(), prefix))
            return
        check(execute(d, [WP, "-version"]).strip() == "25.0-beta (Manganese)", "Frama-C version")
        check("CVC4 1.8" in execute(d, [WP, "-wp-detect"]), "CVC4 not configured")
        rows = list(prefix)
        for abi in ARCHS:
            for case in GOALS:
                rows += goals(d, abi, case)
        rows += partial_byte(d)
        result = inventory(rows, prefix)
        if args == ["--emit"]:
            print("\n".join(rows))
            return
        expected = record.read_text().splitlines()
        check(rows == expected, "\n".join(difflib.unified_diff(expected, rows, lineterm="")))
        print("Fresh routing replay matched,", result)


if __name__ == "__main__":
    main(sys.argv[1:])
