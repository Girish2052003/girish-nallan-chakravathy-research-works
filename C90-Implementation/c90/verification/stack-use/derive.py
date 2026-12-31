"""Derive stack certificates from both sets of pinned objects."""
from pathlib import Path
import sys
import hashlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "trace"))
import capture
from capture import need
from frame import depths, successors
from depend import SIG, EXTERN, REG

WRAPPERS = ("ch_checked_keygen", "ch_checked_encaps", "ch_checked_decaps")
ENTRY = ("ch_keygen", "ch_encaps", "ch_decaps") + WRAPPERS
SYMBOLS = ["collect"] + sorted(set(SIG) - {"collect"}) + list(WRAPPERS)
INDEX = {x:i+1 for i,x in enumerate(SYMBOLS)}


def graph(bits):
    """Emit the maximum local frame and every CALL or tail jump."""
    base, units = capture.C90, capture.UNITS
    edges = {}
    counts = dict(local=0, internal=0, wrapper=0, external=0, recursive=0)
    try:
        for folder in ("trace", "checked-trace"):
            if folder == "checked-trace":
                capture.C90 = base / "checked"
                capture.UNITS = ["checked"]
            report = (HERE.parent/folder/"Report.txt").read_text().splitlines()
            for unit, obj, text, functions in capture.objects(bits):
                line = f"{unit}.o {obj} text {text}"
                need(line in report, (folder,bits,line))
                print(bits,line)
                for name, rows in functions.items():
                    need(name in INDEX and name not in edges, name)
                    height = depths(rows, successors(rows))
                    high = max(height, key=height.get)
                    # Reserve the complete 128-byte ABI red zone at the low point.
                    cases = [(rows[high].pc, "local", "-", height[high]+128)]
                    counts["local"] += 1
                    for j, r in enumerate(rows):
                        if r.op not in ("call","tail"):
                            continue
                        delta = height[j] + 8 if r.op == "call" else 0
                        need(r.op != "tail" or height[j] == 0, r)
                        dst = r.args
                        if dst in REG or "[" in dst:
                            need(name in ("ch_encaps","ch_keygen") and r.op == "call", r)
                            dst = "rng"
                        need(dst in SIG or dst in EXTERN, (name,r))
                        if name == dst:
                            need(name == "collect", r)
                            counts["recursive"] += 1
                        category = "external" if dst in EXTERN else (
                                   "wrapper" if name in WRAPPERS else "internal")
                        counts[category] += 1
                        cases.append((r.pc,r.op,dst,delta))
                    edges[name] = cases
    finally:
        capture.C90, capture.UNITS = base, units
    need(set(edges)==set(SYMBOLS), "symbol coverage")
    print(bits, *[f"{k}={v}" for k,v in counts.items()])
    need(counts["wrapper"] == 9 and counts["recursive"] > 0,counts)
    return edges, counts["internal"]


def assign(edges):
    """Compute distances excluding the bounded collector self-calls."""
    potential = {}
    path = set()
    def visit(name):
        if name in potential:
            return potential[name]
        need(name not in path, ("unexpected call cycle",name))
        path.add(name)
        bound = 0
        for pc, op, target, delta in edges[name]:
            if target == name:
                need(name == "collect", (pc,op))
                continue
            bound = max(bound, delta + (8*fee if target == "collect" else 0) + (visit(target) if target in INDEX else 0))
        path.remove(name)
        potential[name] = bound
        return bound
    fee = max(delta for _,_,target,delta in edges["collect"] if target=="collect")
    for name in SYMBOLS:
        visit(name)
    return potential, fee

def generate(mode, edges, source, table):
    pot, fee = assign(edges)
    print(mode,"collector self-transfer allowance",fee)
    source.write(f"\ndef potential{mode} : Nat → Nat\n")
    for name in SYMBOLS:
        source.write(f"  | {INDEX[name]} => {pot[name]} -- {name}\n")
    source.write("  | _ => 0\n")
    source.write(f"\ndef sites{mode} : List Arc := [\n")
    literals = []
    for name in SYMBOLS:
        for pc,kind,target,delta in edges[name]:
            literals.append(f"  ⟨{INDEX[name]}, {INDEX.get(target,0)}, {pc}, {delta}⟩")
            print(mode, name, hex(pc), kind, target, delta, pot[name], sep="\t", file=table)
    source.write(",\n".join(literals)+"]\n")
    source.write(f"""
theorem valid{mode} : certified sites{mode} potential{mode} {fee} = true := by decide
#print axioms valid{mode}
""")
    for name in ENTRY:
        cap = pot[name]
        print(mode,name,"with recursion allowance",cap)
        source.write(f"""
theorem {name}_{mode} {{extra count used : Nat}}
    (peak : Peak sites{mode} extra {INDEX[name]} count used) (valid : Counts count) :
    used ≤ {cap} + extra :=
  budget valid{mode} peak valid (by decide)
#print axioms {name}_{mode}
""")


def main():
    out = Path(sys.argv[1])
    with (out/"Limits.lean").open("x") as source, (out/"Sites.tsv").open("x") as table:
        table.write("bits\tsymbol\tpc\tkind\ttarget\tdelta\tpotential\n")
        source.write("""import Budget

-- Generated from the pinned objects by derive.py.
namespace Chord.Stack
set_option maxRecDepth 8192
set_option maxHeartbeats 1500000
""")
        total = 0
        for mode in (32,16):
            edges, count = graph(mode)
            total += count
            generate(mode,edges,source,table)
        need(total == 592, total)
        source.write("\nend Chord.Stack\n")
    for path in (out/"Limits.lean", out/"Sites.tsv"):
        print(hashlib.sha256(path.read_bytes()).hexdigest(), " "+path.name)


if __name__ == "__main__":
    main()
