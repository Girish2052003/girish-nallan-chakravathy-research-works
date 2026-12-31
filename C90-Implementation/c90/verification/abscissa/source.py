#!/usr/bin/env python3
"""Lower four straight-line C call sequences to Lean digit expressions.

The surrounding control structure is a reviewed template. A digest check
rejects changes to the normalized routines for either unsigned-long width.
No C abstract machine or alias analysis is implemented here.
"""
import hashlib
from pathlib import Path
import sys
import subprocess
import tempfile
from pycparser import c_ast as C, c_generator, c_parser

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

show = c_generator.CGenerator().visit
OPS = {"ch_add": ("add", 2), "ch_sub": ("sub", 2), "ch_mul": ("mul", 2),
       "ch_sqr": ("square", 1), "ch_half": ("halve", 1)}
REVIEW = (
    "start_curve", "twice", "differential", "multiple", "collect", "ch_valid",
    "ch_set", "select_words", "ch_select", "ch_lt", "ch_cmp", "ch_zero", "ch_bits",
    "ch_at", "ch_scale", "ch_div", "add_words", "sub_words", "ch_isub", "pad",
    "reduce_once", "ch_add", "ch_sub", "ch_half", "ch_mul", "ch_sqr", "power",
    "ch_leg", "ch_init", "ch_bound",
)


def need(test, message):
    if not test:
        raise ValueError(message)


def require(node, text):
    need("".join(show(node).split()) == "".join(text.split()), show(node))


def lower(nodes, env, outputs):
    """Read each argument before updating the digit name bound to a target."""
    env = dict(env)
    lines = []
    for stmt in nodes:
        if isinstance(stmt, C.Decl):
            need(stmt.init is None, show(stmt))
            continue
        if isinstance(stmt, C.Assignment):
            require(stmt, "f->d = c->one")
            env["&f->d"] = "k.unit"
            continue
        need(isinstance(stmt, C.FuncCall) and isinstance(stmt.name, C.ID), show(stmt))
        op, arity = OPS[stmt.name.name]
        ctx, dst, *args = map(show, stmt.args.exprs)
        need(ctx == "c" and dst.startswith("&") and len(args) == arity, show(stmt))
        body = " ".join([op, "c", *(env[a] for a in args)])
        name = "t" + str(len(lines))
        lines.append(f"  let {name} := {body}")
        env[dst] = name
    result = ", ".join(env[x] for x in outputs)
    lines.append("  (" + result + ")" if len(outputs) == 2 else "  " + result)
    return "\n".join(lines)


def translation(width, small):
    # Parse value paths in all three configurations used by ArrayDeployment.
    # These are preprocessor settings, independent of the host ABI.
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        (root / "limits.h").write_text(
            "#define CHAR_BIT 8\n#define UINT_MAX 4294967295UL\n"
            f"#define ULONG_MAX {2**width-1}UL\n")
        (root / "stddef.h").write_text(
            "#ifndef PARSE_SIZE\n#define PARSE_SIZE\ntypedef unsigned long size_t;\n#endif\n")
        (root / "string.h").write_text("")
        args = ["cc", "-E", "-std=c90", "-nostdinc", "-I", work, "-I", str(ROOT)]
        if small:
            args.append("-DCH_SMALL")
        definitions = {}
        for file in ("action.c", "field.c"):
            text = subprocess.check_output(args + [str(ROOT / file)], text=True)
            tree = c_parser.CParser().parse(text)
            for item in tree.ext:
                if isinstance(item, C.FuncDef):
                    name = item.decl.name
                    need(name not in definitions, "duplicate function " + name)
                    definitions[name] = item
        return definitions


def derive(width, small):
    fs = translation(width, small)
    tag = "small64" if small else f"ulong{width}"
    pin = "".join(hashlib.sha256(show(fs[n]).encode()).hexdigest() +
                  f"  {tag}/{n}\n" for n in REVIEW)
    start, twice, diff, v = (fs[n].body.block_items for n in
                             ("start_curve", "twice", "differential", "ch_valid"))
    ctx = {"a": "a", "&c->two": "(two k)"}
    base = {"&p->x": "P.1", "&p->z": "P.2"}
    out = ("&out->x", "&out->z")
    first = lower(start, ctx, ("&f->n", "&f->d"))
    db = lower(twice, {**base, "&f->n": "F.1", "&f->d": "F.2"}, out)
    plus = lower(diff, {**base, "&q->x": "Q.1", "&q->z": "Q.2",
                        "&diff->x": "D.1", "&diff->z": "D.2"}, out)
    require(v[10], "if (((!c->n) || (c->n > 131)) || (ch_cmp(a, &c->p) >= 0)) return 0;")
    disc = lower(v[11:14], ctx, ("&t",))
    require(v[14], "if (ch_leg(c,&t) != (-1)) return 0;")
    require(v[15], "start_curve(c,&f,a)")
    require(v[16], "for (i=0;i<c->n;++i) seen[i]=0;")
    require(v[17], "ch_set(&bound,1)")
    require(v[18], "p.x = c->two")
    require(v[19], "p.z = c->one")
    need(isinstance(v[20], C.While), "missing public scan")
    require(v[20].cond, "!ch_zero(&p.x)")
    require(v[20].stmt.block_items[-1], "ch_add(c,&p.x,&p.x,&c->one)")
    require(v[21], "return 0;")
    require(fs["ch_sqr"].body.block_items[0], "ch_mul(c,r,a,a)")
    return pin, f"""/- Generated from action.c by source.py for both unsigned-long widths.
    Straight-line calls are translated. The control template is reviewed. -/
import ArrayControl

namespace Chord.Abscissa.Array.Source
open Chord.C90.Limbs Chord.C90.ZWords
variable {{h : ℕ}} {{c : FieldCtx h}}

def beginCurve (k : Constants c) (a : Digits) :=
{first}

def double (c : FieldCtx h) (F P : Point) :=
{db}

def sum (c : FieldCtx h) (D P Q : Point) :=
{plus}

def testInput (k : Constants c) (a : Digits) :=
{disc}

def run (k : Constants c) (qs : List ℕ) (xs : Digits) :=
  if qs.length=0 ∨ 131<qs.length ∨ compare c xs (padded c.cap c.ps) ≥ 0 then false
  else
    let a := xs.take c.n
    if legendre k qs (testInput k a) ≠ -1 then false
    else scan k (beginCurve k a) qs (2*h+1) (two k) (fun _ => false) (scalarOne c)

theorem begin_eq (k : Constants c) (a : Digits) : beginCurve k a = start k a := rfl
theorem double_eq (c : FieldCtx h) (F P : Point) : double c F P = twice c F P := rfl
theorem sum_eq (c : FieldCtx h) (D P Q : Point) :
    sum c D P Q = differential c D P Q := rfl
theorem test_eq (k : Constants c) (a : Digits) : testInput k a = discriminant k a := rfl

theorem run_eq [Fact (2*h+1).Prime] {{qs : List ℕ}} {{xs : Digits}} {{a : ℕ}}
    (k : Constants c) (fac : Factors c qs) (wx : Chord.C90.ZWords.Words c xs a) :
    run k qs xs = valid k qs xs := by
  rw [run,valid]
  split
  · rfl
  next ok =>
    have small := (compare_modulus wx).mp
      (lt_of_not_ge (fun bad => ok (Or.inr (Or.inr bad))))
    have same := gate_rebuilt k fac (canonical_input wx small).2
    simp only [test_eq,begin_eq,ne_eq,same]

#print axioms begin_eq
#print axioms double_eq
#print axioms sum_eq
#print axioms test_eq
#print axioms run_eq
end Chord.Abscissa.Array.Source
"""


def main():
    parsed = [derive(32, False), derive(64, False), derive(64, True)]
    need(len({x[1] for x in parsed}) == 1, "Value translations differ across layouts")
    pin = "".join(x[0] for x in parsed)
    if sys.argv[1:] == ["--review"]:
        print(pin, end="")
        return
    need(not sys.argv[1:], "usage: source.py [--review]")
    need(pin == (HERE / "Reviewed.sha256").read_text(),
         "Normalized C routines changed. Review the value-model boundary.")
    print(parsed[0][1], end="")


if __name__ == "__main__":
    main()
