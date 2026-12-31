"""Generate and replay the key-selection and status proof for ch_keygen."""
import collections
import difflib
import json
from pathlib import Path
import re
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import extract
from routing import VERSION, collect, keep_contract
from run import ARCHS, C90, WP, check, digest, execute

FILES = ("../../chord.c", "../../chord.h", "../../internal.h", "extract.py",
         "contracts.acsl", "run.py", "receiver.acsl", "routing.py",
         "keygen.py", "keygen.acsl", "check-keygen.sh")
COUNT = 228


def source():
    src = extract.SOURCE
    check(src.count("\nint ch_keygen(") == 1, "expected one ch_keygen definition")
    start = src.index("\nint ch_keygen(")+1
    raw = src[start:src.index("\n}\n", start)+3]
    a = raw.index("    struct {")
    b = raw.index("    } w;")+len("    } w;")
    declaration = raw[a:b].strip().removesuffix(" w;")
    local = "    key_work w;"
    code = raw[:a]+local+raw[b:]
    check(code.replace(local, "    "+declaration+" w;") == raw, "keygen declaration differs")
    p = (HERE / "keygen.acsl").read_text(encoding="ascii")
    p = p.replace("@@TYPE@@", "typedef "+declaration+" key_work;")
    p = p.replace("@@OUTPUT@@", extract.function("output").rstrip())
    pick = extract.shared_contract("pick")+extract.function("pick").split("\n{", 1)[0]+";\n"
    p = p.replace("@@PICK@@", pick)
    p = p.replace("@@KEEP@@", keep_contract())
    check("@@" not in p, "unresolved template")
    notes = []

    def before(anchor, text):
        notes.append((anchor, text+"\n"))

    before('    found =',r"""    /*@ assert inputs: invoked(pk_len,sk_len); */
    /*@ assert empty: selected(pk,sk,2); */""")
    before('    for (',r"""    /*@ loop invariant 0<=i<=2;
        loop invariant cursor==i;
        loop invariant past: i>0 ==> response(0)!=0;
        loop invariant both: i>1 ==> response(1)!=0;
        loop invariant chosen: found==(choice(i)==2 ? 0:1);
        loop invariant flag: complete==0 || complete==1;
        loop invariant alive: complete==1 <==> intact(i);
        loop invariant held_pk: \forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i)==2 ? 0 : (unsigned char)encoded(choice(i),j));
        loop invariant held_sk: \forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i)==2 ? 0 : secret(choice(i),j));
        loop assigns i,cursor,found,complete,take,ok,w,pk[0..pk_len-1],sk[0..sk_len-1];
        loop variant 2-i; */""")
    before('        if (!rng',r"""        /*@ assert sep_pk: \base_addr(pk)!=\base_addr(&w.raw[0]); */
        /*@ assert sep_sk: \base_addr(sk)!=\base_addr(&w.raw[0]); */
        /*@ assert sep: \separated(pk+(0..pk_len-1),sk+(0..sk_len-1),&w); */
        /*@ calls provider; */""")
    before('            return CH_RANDOM;',r"""            /*@ assert failed: response(i)==0; */
            /*@ assert erased: selected(pk,sk,2); */""")
    before('        if (c.n',r"""        /*@ assert pk1: \forall integer j; 0<=j<pk_len ==> pk[j]==\at(pk[j],LoopCurrent); */
        /*@ assert sk1: \forall integer j; 0<=j<sk_len ==> sk[j]==\at(sk[j],LoopCurrent); */
        /*@ assert returned: response(i)!=0; */""")
    before('        exponents(',r"""        /*@ assert pk2: \forall integer j; 0<=j<pk_len ==> pk[j]==\at(pk[j],LoopCurrent); */
        /*@ assert sk2: \forall integer j; 0<=j<sk_len ==> sk[j]==\at(sk[j],LoopCurrent); */
        /*@ assert octet: w.raw[0]==secret(i,0); */
        /*@ assert raw_bytes: \forall integer j; 0<=j<sk_len ==> w.raw[j]==secret(i,j); */""")
    before('        complete &=',r"""        /*@ assert ok_bit: ok==(action(i)!=0 ? 1:0); */""")
    before('        take =',r"""        /*@ assert next_flag: complete==0 || complete==1; */
        /*@ assert next_status: complete==1 <==> intact(i+1); */""")
    before('        ch_write(',r"""        /*@ assert take_bit: take==0 || take==1; */
        /*@ assert take_condition: take==1 <==> found==0 && candidate(i); */
        /*@ assert row_chosen: choice(i+1)==(take==1 ? i : choice(i)); */""")
    before('        pick(pk,',r"""        /*@ assert pk3: \forall integer j; 0<=j<pk_len ==> pk[j]==\at(pk[j],LoopCurrent); */
        /*@ assert sk3: \forall integer j; 0<=j<sk_len ==> sk[j]==\at(sk[j],LoopCurrent); */
        /*@ assert in_pk: \forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i)==2 ? 0 : (unsigned char)encoded(choice(i),j)); */
        /*@ assert still_sk: \forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i)==2 ? 0 : secret(choice(i),j)); */
        /*@ assert out_wire: \forall integer j; 0<=j<pk_len ==> w.encoded[j]==(unsigned char)encoded(i,j); */""")
    before('        pick(sk,',r"""        /*@ assert keep_pk: take==0 ==> (\forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i)==2 ? 0 : (unsigned char)encoded(choice(i),j))); */
        /*@ assert in_sk: \forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i)==2 ? 0 : secret(choice(i),j)); */
        /*@ assert wire_again: \forall integer j; 0<=j<pk_len ==> w.encoded[j]==(unsigned char)encoded(i,j); */
        /*@ assert out_pk: take==1 ==> (\forall integer j; 0<=j<pk_len ==> pk[j]==(unsigned char)encoded(i,j)); */
        /*@ assert final_pk0: take==0 ==> (\forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i+1)==2 ? 0 : (unsigned char)encoded(choice(i+1),j))); */
        /*@ assert final_pk1: take==1 ==> (\forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i+1)==2 ? 0 : (unsigned char)encoded(choice(i+1),j))); */
        /*@ assert final_pk: \forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i+1)==2 ? 0 : (unsigned char)encoded(choice(i+1),j)); */
        /*@ assert sep_row: \forall integer j; 0<=j<pk_len ==>
           \separated(pk+j,sk+(0..sk_len-1)); */
        /*@ ghost BeforeSecret: ; */
        /*@ assert in_tape: \forall integer j; 0<=j<sk_len ==> w.raw[j]==secret(i,j); */""")
    before('        found |=',r"""        /*@ assert frame: \forall integer j; 0<=j<pk_len ==> pk[j]==\at(pk[j],BeforeSecret); */
        /*@ assert keep_sk: take==0 ==> (\forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i)==2 ? 0 : secret(choice(i),j))); */
        /*@ assert tape_again: \forall integer j; 0<=j<sk_len ==> w.raw[j]==secret(i,j); */
        /*@ assert out_sk: take==1 ==> (\forall integer j; 0<=j<sk_len ==> sk[j]==secret(i,j)); */
        /*@ assert still_pk: \forall integer j; 0<=j<pk_len ==>
           pk[j]==(choice(i+1)==2 ? 0 : (unsigned char)encoded(choice(i+1),j)); */
        /*@ assert final_sk0: take==0 ==> (\forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i+1)==2 ? 0 : secret(choice(i+1),j))); */
        /*@ assert final_sk1: take==1 ==> (\forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i+1)==2 ? 0 : secret(choice(i+1),j))); */
        /*@ assert final_sk: \forall integer j; 0<=j<sk_len ==>
           sk[j]==(choice(i+1)==2 ? 0 : secret(choice(i+1),j)); */""")
    before('    keep(pk,',r"""    /*@ assert end_flags: (complete==0 || complete==1) && (found==0 || found==1); */
    /*@ assert gate: (complete & found)==(complete==1 && found==1 ? 1:0); */""")
    before('    keep(sk,',r"""    /*@ assert emitted: \forall integer j; 0<=j<pk_len ==>
           pk[j]==(complete==1 && found==1 ? (unsigned char)encoded(choice(2),j) : 0); */""")
    before('    return CH_INTERNAL *',r"""    /*@ assert released: \forall integer j; 0<=j<sk_len ==>
           sk[j]==(complete==1 && found==1 ? secret(choice(2),j) : 0); */
    /*@ assert mask00: complete==0 && found==0 ==> (int)(unsigned)(complete & (unsigned)(1-found))==0; */
    /*@ assert mask01: complete==0 && found==1 ==> (int)(unsigned)(complete & (unsigned)(1-found))==0; */
    /*@ assert mask10: complete==1 && found==0 ==> (int)(unsigned)(complete & (unsigned)(1-found))==1; */
    /*@ assert mask11: complete==1 && found==1 ==> (int)(unsigned)(complete & (unsigned)(1-found))==0; */
    /*@ assert bit32: (int)(unsigned)(complete & (unsigned)(1-found)) == (complete & (1-found)); */
    /*@ assert bounded32: 0<=(int)(unsigned)(complete & (unsigned)(1-found))<=1; */
    /*@ assert arithmetic: CH_INTERNAL*(int)(unsigned)(1-complete)+
           CH_RETRY*(int)(complete & (unsigned)(1-found))==verdict(complete,found); */
    /*@ assert expanded: status(pk_len,sk_len,verdict(complete,found)); */""")

    return p+collect("ch_keygen", code, "ch_clear(&w,", "wipe_work(&w,", notes, count=2)


def goals(d, abi):
    print(f"WP {abi} ch_keygen", file=sys.stderr, flush=True)
    cpp = "-I"+str(C90)+(" -DCH_SMALL" if abi=="LP64-small" else "")
    args = [WP, "-machdep", ARCHS[abi], "-cpp-extra-args="+cpp, "-wp", "-wp-rte",
            "-wp-check-memory-model", "-wp-volatile", "-wp-par", "1",
            "-wp-prover", "cvc4", "-wp-timeout", "30", "-wp-cache", "none",
            "-wp-no-cache-env", "-rte-no-pointer-call",
            "-wp-report-json", "keygen.json", "keygen.c"]
    log = execute(d, args)
    totals = json.loads((d/"keygen.json").read_text())["wp:global"]["wp:main"]
    lines = re.findall(r"^\[wp\] \[(Qed|CVC4 1\.8)\] Goal (\S+) : Valid\b", log, re.M)
    summary = re.findall(r"^\[wp\] Proved goals:\s*(\d+) / (\d+)", log, re.M)
    check(len(lines) == COUNT and totals["valid"] == totals["total"] == COUNT
          and summary == [(str(COUNT), str(COUNT))], abi, log)
    warnings = re.findall(r"^\[wp\] .*?Warning:\s*([^\n]+)", log, re.M)
    check(len(warnings) == log.count("Warning:"), log)
    return ([f"WP {abi} keygen {COUNT} valid"] + sorted("warning "+x for x in warnings)
            + sorted(f"valid {goal} {prover}" for prover, goal in lines))


def inventory(rows, prefix):
    check(rows[:len(prefix)] == prefix, "keygen input or tool record differs")
    pos = len(prefix)
    for abi in ARCHS:
        check(rows[pos] == f"WP {abi} keygen {COUNT} valid", abi, "summary")
        pos += 1
        while rows[pos].startswith("warning "):
            pos += 1
        names = collections.Counter()
        for row in rows[pos:pos+COUNT]:
            match = re.fullmatch(r"valid (typed_\w+) (Qed|CVC4 1\.8)", row)
            check(match, "unexpected WP entry", row)
            names[match[1]] += 1
        check(len(names) == COUNT-1 and any("call_point_provider" in k and v==2
                                            for k,v in names.items()), "callback target missing")
        for suffix in ("exact", "random_iff", "reached", "first_failure", "both_calls",
                       "wrong_pk", "wrong_sk", "pk_bytes", "sk_bytes"):
            for part in (1, 2):
                check(f"typed_ch_keygen_ensures_{suffix}_part{part}" in names,
                      "missing postcondition", suffix, part)
        pos += COUNT
    check(pos == len(rows), "trailing entries")
    return f"{COUNT*len(ARCHS)} key generation WP goals"


def main(args):
    check(args in ([], ["--inventory"], ["--emit"]), "expected --inventory or --emit or no arguments")
    record = HERE/"KEYGEN.txt"
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        unit = d/"keygen.c"
        unit.write_bytes(source().encode("ascii"))
        prefix = ([VERSION]+[f"{digest(HERE/name)}  {name}" for name in FILES]
                  +[f"{digest(unit)}  generated/keygen.c"])
        if args == ["--inventory"]:
            print("Keygen records match inputs,", inventory(record.read_text().splitlines(), prefix))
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
        print("Fresh keygen replay matched,", result)


if __name__ == "__main__":
    main(sys.argv[1:])
