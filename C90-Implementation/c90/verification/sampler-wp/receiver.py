"""Generate and replay the decision and output contract for ch_decaps."""
import difflib
import json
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
         "contracts.acsl", "run.py", "receiver.acsl", "receiver.py", "check-receiver.sh")
COUNT = 154


def source():
    original = extract.SOURCE
    check(original.count("\nint ch_decaps(") == 1, "expected one ch_decaps definition")
    start = original.index("\nint ch_decaps(")+1
    raw = original[start:original.index("\n}\n", start)+3]
    check("/*@" not in raw and raw.count("{") == raw.count("}"), "unexpected ch_decaps body")

    # Give the anonymous local aggregate a name only to type the wipe contract.
    a = raw.index("    struct {")
    b = raw.index("    } w;")+len("    } w;")
    declaration = raw[a:b].strip().removesuffix(" w;")
    local = "    receiver_work w;"
    code = raw[:a]+local+raw[b:]
    template = (HERE / "receiver.acsl").read_text(encoding="ascii")
    pair = re.findall(r"^typedef struct .*? pair;$", original, re.M)
    check(len(pair) == 1 and template.count(pair[0]) == 1, "pair type mismatch")

    # ch_clear has two disjoint signatures here. Specialize its byte-buffer
    # use in output to distinguish it from the receiver_work use in ch_decaps.
    output = extract.function("output").rstrip()
    check(output.count("ch_clear(") == 1, "missing output wipe call")
    output = output.replace("ch_clear(", "wipe_bytes(")
    front = template.replace("@@TYPE@@", "typedef "+declaration+" receiver_work;")
    front = front.replace("@@OUTPUT@@", output)
    check("@@" not in front, "unresolved template")
    # Match the keep interface proved by the selection unit. That unit also
    # has the scalar mask law independently checked by the CBMC harness.
    leaf = extract.mask("keep", False)
    signature = extract.function("keep").split("\n{", 1)[0]
    contract = "/*@ "+leaf[leaf.index("    requires 0 < n"):leaf.index(signature)].lstrip()
    check(front.count(contract+signature+";") == 1, "different keep contract")
    notes = []

    def before(anchor, comment):
        nonlocal code
        check(code.count(anchor) == 1, "ambiguous insertion point", anchor)
        check(not re.sub(r"/\*@.*?\*/", "", comment, flags=re.S).strip(), "non-ACSL text")
        notes.append((anchor, comment+"\n"))
        code = code.replace(anchor, comment+"\n"+anchor)

    before('    exponents(',r"""    /*@ assert initial: is_bit(invalid) && (invalid == 1 <==> top_bad(sk[0])); */""")
    before('    ch_write(',r"""    /*@ assert base: ok == ((base_ok!=0) ? 1:0); */
    /*@ assert invalid_bit: is_bit(invalid) && (invalid == 1 <==> malformed(sk[0])); */""")
    before('    ok &= (unsigned)encrypt',r"""    /*@ assert unpadded: ok == ((base_ok!=0) && (pad_ok!=0) ? 1:0); */""")
    before('    diff =',r"""    /*@ assert successful: is_bit(ok) && (ok == 1 <==> usable); */
    /*@ assert layout: \forall integer j; 0<=j<ct_len ==> w.check[j]==(unsigned char)repeated(j); */
    /*@ assert expected: \forall integer j; 0<=j<key_len ==> key[j]==(unsigned char)secret(j); */""")
    before('    for (',r"""    /*@ loop invariant 0<=i<=ct_len;
        loop invariant equal: diff==0 <==> same(ct,i);
        loop assigns diff,i;
        loop variant ct_len-i; */""")
    before('        diff |=',r"""        /*@ assert at: w.check[i]==(unsigned char)repeated(i); */
        /*@ assert step: same(ct,i+1) <==> same(ct,i) && ct[i]==w.check[i]; */
        /*@ assert octet: (unsigned)(ct[i]^w.check[i])==(ct[i]^w.check[i]); */
        /*@ assert zero: (unsigned)(ct[i]^w.check[i])==0 <==> ct[i]==w.check[i]; */""")
    before('    keep(',r"""    /*@ assert matches: is_bit(match) && (match==1 <==> same(ct,ct_len)); */
    /*@ assert flag: ((1-invalid) & ok & match) ==
             (invalid==0 && ok==1 && match==1 ? 1:0); */""")
    before('    ch_clear(',r"""    /*@ assert released: \forall integer j; 0<=j<key_len ==>
           key[j]==(invalid==0 && ok==1 && match==1 ? (unsigned char)secret(j) : 0); */""")
    before('    return CH_INVALID *',r"""    /*@ assert bounds: (invalid==0 || invalid==1) && (ok==0 || ok==1) && (match==0 || match==1); */
    /*@ assert minus: (unsigned)(1-invalid)==1-invalid && (unsigned)(1-ok)==1-ok &&
                     (unsigned)(1-match)==1-match; */
    /*@ assert complement: ((ok & (1-match))==0 || (ok & (1-match))==1); */
    /*@ assert masked: (int)(ok & (1-match)) == (ok & (1-match)); */
    /*@ assert real_mask: (int)(ok & (unsigned)(1-match)) == (ok & (1-match)); */
    /*@ assert mask00: ok==0 && match==0 ==> (int)(unsigned)(ok & (unsigned)(1-match))==0; */
    /*@ assert mask01: ok==0 && match==1 ==> (int)(unsigned)(ok & (unsigned)(1-match))==0; */
    /*@ assert mask10: ok==1 && match==0 ==> (int)(unsigned)(ok & (unsigned)(1-match))==1; */
    /*@ assert mask11: ok==1 && match==1 ==> (int)(unsigned)(ok & (unsigned)(1-match))==0; */
    /*@ assert bit32: (int)(unsigned)(ok & (unsigned)(1-match)) == (ok & (1-match)); */
    /*@ assert bounded32: 0<=(int)(unsigned)(ok & (unsigned)(1-match))<=1; */
    /*@ assert real_bits: (int)invalid==invalid && (int)(unsigned)(1-invalid)==1-invalid &&
                    (int)(unsigned)(1-ok)==1-ok; */
    /*@ assert local: CH_INVALID*invalid + (1-invalid)*
        (CH_INTERNAL*(1-ok)+CH_REJECT*(ok & (1-match)))==verdict(invalid,ok,match); */
    /*@ assert arithmetic: CH_INVALID*(int)invalid + (int)(unsigned)(1-invalid)*
        (CH_INTERNAL*(int)(unsigned)(1-ok)+CH_REJECT*(int)(ok & (unsigned)(1-match)))==verdict(invalid,ok,match); */
    /*@ assert sum_range: -7<=CH_INTERNAL*(int)(unsigned)(1-ok)+
           CH_REJECT*(int)(unsigned)(ok & (unsigned)(1-match))<=0; */
    /*@ assert product: -7<=(int)(unsigned)(1-invalid)*
        (CH_INTERNAL*(int)(unsigned)(1-ok)+CH_REJECT*(int)(unsigned)(ok & (unsigned)(1-match)))<=0; */
    /*@ assert expanded: status(key_len,sk_len,sk[0],ct,ct_len,verdict(invalid,ok,match)); */
    /*@ assert bytes: \forall integer j; 0<=j<key_len ==>
           key[j]==(verdict(invalid,ok,match)==CH_OK ? (unsigned char)secret(j) : 0); */""")
    # Reverse all inserted text and the two type specializations.
    stripped = code
    for anchor, note in reversed(notes):
        check(stripped.count(note+anchor) == 1, "reversal failed", anchor)
        stripped = stripped.replace(note+anchor, anchor)
    check(stripped.replace(local, "    "+declaration+" w;") == raw, "receiver bytes differ")
    check(output.replace("wipe_bytes(", "ch_clear(")+"\n" == extract.function("output"),
          "output bytes differ")
    return front+code


def goals(d, abi):
    print(f"WP {abi} ch_decaps", file=sys.stderr, flush=True)
    cpp = "-I"+str(C90)+(" -DCH_SMALL" if abi=="LP64-small" else "")
    args = [WP, "-machdep", ARCHS[abi], "-cpp-extra-args="+cpp, "-wp", "-wp-rte",
            "-wp-check-memory-model", "-wp-volatile", "-wp-par", "1",
            "-wp-prover", "cvc4", "-wp-timeout", "18", "-wp-cache", "none",
            "-wp-no-cache-env", "-wp-report-json", "receiver.json", "receiver.c"]
    log = execute(d, args)
    totals = json.loads((d/"receiver.json").read_text())["wp:global"]["wp:main"]
    lines = re.findall(r"^\[wp\] \[(Qed|CVC4 1\.8)\] Goal (\S+) : Valid\b", log, re.M)
    summary = re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", log, re.M)
    check(len(lines) == COUNT and totals["valid"] == totals["total"] == COUNT
          and summary == [(str(COUNT), str(COUNT))] and "Warning:" not in log, abi, log)
    return [f"WP {abi} receiver {COUNT} valid"] + sorted(
        f"valid {goal} {prover}" for prover, goal in lines)


def inventory(rows, prefix):
    check(rows[:len(prefix)] == prefix, "receiver input or tool record differs")
    pos = len(prefix)
    for abi in ARCHS:
        check(rows[pos] == f"WP {abi} receiver {COUNT} valid", abi, "summary")
        pos += 1
        names = set()
        for row in rows[pos:pos+COUNT]:
            match = re.fullmatch(r"valid (typed_\w+) (Qed|CVC4 1\.8)", row)
            check(match, "unexpected WP entry", row)
            names.add(match[1])
        check(len(names) == COUNT, "duplicate or missing WP entries")
        for suffix in ("exact", "wrong_buffer", "key_bytes"):
            check("typed_ch_decaps_ensures_"+suffix in names, "missing postcondition", suffix)
        check("typed_lemma_gate_result" in names, "missing status lemma")
        pos += COUNT
    check(pos == len(rows), "trailing entries")
    return f"{COUNT*len(ARCHS)} receiver WP goals"


def main(args):
    check(args in ([], ["--inventory"], ["--emit"]), "expected --inventory or --emit or no arguments")
    record = HERE/"RECEIVER.txt"
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        unit = d/"receiver.c"
        unit.write_bytes(source().encode("ascii"))
        prefix = ([VERSION]+[f"{digest(HERE/name)}  {name}" for name in FILES]
                  +[f"{digest(unit)}  generated/receiver.c"])
        if args == ["--inventory"]:
            print("Receiver records match inputs,", inventory(record.read_text().splitlines(), prefix))
            return
        check(execute(d, [WP, "-version"]).strip() == "25.0-beta (Manganese)", "Frama-C version")
        check("CVC4 1.8" in execute(d, [WP, "-wp-detect"]), "CVC4 not configured")
        rows = list(prefix)
        for abi in ARCHS:
            rows += goals(d, abi)
        result = inventory(rows, prefix)
        if args == ["--emit"]:
            print("\n".join(rows))
            return
        expected = record.read_text().splitlines()
        check(rows == expected, "\n".join(difflib.unified_diff(expected, rows, lineterm="")))
        print("Fresh receiver replay matched,", result)


if __name__ == "__main__":
    main(sys.argv[1:])
