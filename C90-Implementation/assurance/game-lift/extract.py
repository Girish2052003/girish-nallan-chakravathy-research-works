"""Generate EasyCrypt expressions for the reviewed C90 control fragments.
No parsing of the mathematical oracle or emulation of C memory is implied.
"""
import argparse
from hashlib import sha256
import os
from pathlib import Path
import re
import subprocess
import tempfile

from pycparser import c_ast as C, c_generator, c_parser

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1] / "c90"
GEN = c_generator.CGenerator()


def require(cond, msg):
    if not cond:
        raise ValueError(msg)


def parse(bits, changes=None):
    """The selected expressions do not depend on host headers or ABI typedefs."""
    with tempfile.TemporaryDirectory() as work:
        d = Path(work)
        (d / "stddef.h").write_text(
            "#ifndef HAVE_SIZE_T\n#define HAVE_SIZE_T\ntypedef unsigned long size_t;\n#endif\n")
        (d / "limits.h").write_text(
            f"#define CHAR_BIT 8\n#define UINT_MAX 4294967295UL\n#define ULONG_MAX {2**bits - 1}UL\n")
        (d / "string.h").write_text("")
        src = []
        for name in ("chord.c", "checked/checked.c", "tape/tape.c", "field.c"):
            content = (ROOT / name).read_text(encoding="ascii")
            if changes and changes[0] == name:
                _, old, new = changes
                require(content.count(old) == 1, f"invalid negative control {name}: {old}")
                content = content.replace(old, new)
            src.append(content)
        command = [os.getenv("CC", "cc"), "-std=c90", "-E", "-P", "-nostdinc", "-I", str(d),
                   "-I", str(ROOT), "-I", str(ROOT / "checked"), "-I", str(ROOT / "tape"),
                   "-x", "c", "-"]
        plain = subprocess.check_output(command, input="\n".join(src), text=True)
    parsed = c_parser.CParser().parse(plain)
    words = [GEN.visit(node) for node in parsed.ext
             if isinstance(node, C.Typedef) and node.name == "ch_word"]
    expected = "unsigned int" if bits == 64 else "unsigned short"
    require(words == [f"typedef {expected} ch_word"], f"limb branch mismatch: {words}")
    result = {}
    for fn in parsed.ext:
        if isinstance(fn, C.FuncDef):
            require(fn.decl.name not in result, "duplicate function")
            result[fn.decl.name] = fn
    return result


def code(node):
    return GEN.visit(node)


def const(node):
    require(isinstance(node, C.Constant) and re.fullmatch(r"[0-9]+[uUlL]*", node.value),
            f"unsupported literal {code(node)}")
    return int(node.value.rstrip("ulUL"))


def truth(node, env):
    """Boolean interpretation. Bitwise operands are required to be flags."""
    raw = code(node)
    if raw in env:
        return f"({env[raw]} <> 0)" if raw in ("n","length","cursor.left") else env[raw]
    if isinstance(node, C.Constant) and const(node) in (0, 1):
        return ("false", "true")[const(node)]
    if isinstance(node, C.Cast) and code(node.to_type) in ("unsigned", "int"):
        return truth(node.expr, env)
    if isinstance(node, C.UnaryOp) and node.op == "!":
        return f"(!{truth(node.expr, env)})"
    if isinstance(node, C.BinaryOp):
        if node.op in ("&&", "&", "||", "|"):
            op = "/\\" if node.op.startswith("&") else "\\/"
            return f"({truth(node.left, env)} {op} {truth(node.right, env)})"
        if node.op == "-" and const(node.left) == 1:
            return f"(!{truth(node.right, env)})"
        if node.op in ("==", "!=", "<", ">", "<=", ">="):
            if node.op in (">", ">="):
                op = "<" if node.op == ">" else "<="
                return f"({number(node.right, env)} {op} {number(node.left, env)})"
            op = {"==": "=", "!=": "<>"}.get(node.op, node.op)
            return f"({number(node.left, env)} {op} {number(node.right, env)})"
    raise ValueError(f"untranslated predicate {raw}")


def number(node, env):
    """Mathematical integer interpretation on in-range terms and flag casts."""
    raw = code(node)
    if raw in env:
        return env[raw]
    if isinstance(node, C.Constant):
        return str(const(node))
    if isinstance(node, C.UnaryOp) and node.op == "-":
        return f"(-{number(node.expr, env)})"
    if isinstance(node, C.Cast) and code(node.to_type) == "int":
        return f"(b2i {truth(node.expr, env)})"
    if isinstance(node, C.BinaryOp):
        if node.op in ("+", "-", "*", "/"):
            op = "%/" if node.op == "/" else node.op
            return f"({number(node.left, env)} {op} {number(node.right, env)})"
        if node.op in ("&", "|"):
            return f"(b2i {truth(node, env)})"
    raise ValueError(f"untranslated integer {raw}")


def change(statement, env):
    require(isinstance(statement, C.Assignment), "expected assignment")
    name = code(statement.lvalue)
    require(name in env, f"unknown output {name}")
    rhs = statement.rvalue
    if statement.op in ("&=", "|=", "+=", "-="):
        rhs = C.BinaryOp(statement.op[0], statement.lvalue, rhs)
    else:
        require(statement.op == "=", "unsupported update")
    return rhs


def flag(statement, env, name):
    require(code(statement.lvalue) == name, f"expected write to {name}")
    return truth(change(statement, env), env)


def control(call, name, dst, env):
    require(code(call.name) == name and code(call.args.exprs[0]) == dst,
            f"expected {name} on {dst}")
    return truth(call.args.exprs[-1], env)


def loop_count(node):
    require(isinstance(node, C.For) and code(node.init) == "i = 0" and
            code(node.next) == "++i" and node.cond.op == "<" and
            code(node.cond.left) == "i", "unexpected sampler loop")
    return const(node.cond.right)


def keys(body):
    loop = body[13]
    count = loop_count(loop)
    require(count == 2, "expected two draws")
    b = loop.stmt.block_items
    env = {"found": "found", "complete": "complete", "take": "select",
           "ok": "ok", "base_action(&c, &w.u, w.e)": "(actionK row)",
           "ch_zero(&w.u)": "(!nonzeroK row)", "rng(state, w.raw, sk_len)": "(rngK row)"}
    return f"""
op src_key_init : bool * bool * tapeK option * tapeK option =
  ({flag(body[11],env,'found')}, {flag(body[12],env,'complete')}, None, None).

op src_key_failed (row:tapeK) = {truth(b[0].cond,env)}.

op src_key_next (s:bool * bool * tapeK option * tapeK option) (row:tapeK) =
  let found = s.`1 in
  let complete = s.`2 in
  let ok = {flag(b[3],env,'ok')} in
  let next_complete = {flag(b[4],env,'complete')} in
  let select = {flag(b[5],env,'take')} in
  let pk = if {control(b[7],'pick','pk',env)} then Some row else s.`3 in
  let sk = if {control(b[8],'pick','sk',env)} then Some row else s.`4 in
  ({flag(b[9],env,'found')}, next_complete, pk, sk).

op src_keys (x y:tapeK) : int * tapeK option * tapeK option * int =
  if src_key_failed x then ({number(b[0].iftrue.block_items[-1].expr,env)},None,None,1) else
  let s = src_key_next src_key_init x in
  if src_key_failed y then ({number(b[0].iftrue.block_items[-1].expr,env)},None,None,{count}) else
  let t = src_key_next s y in
  let found = t.`1 in
  let complete = t.`2 in
  ({number(body[17].expr,env)},
   if {control(body[14],'keep','pk',env)} then t.`3 else None,
   if {control(body[15],'keep','sk',env)} then t.`4 else None, {count}).
"""


def messages(body):
    b = body[17].stmt.block_items
    env = {"found": "found", "valid": "good", "rng(state, a, n)": "(rngM row)",
           "below(a, bound, n)": "(validM row)"}
    return f"""
op src_count = {loop_count(body[17])}.
op src_initial = {flag(body[16],env,'found')}.
op src_message (found:bool) (chosen:tapeM option) (row:tapeM) =
  if {truth(b[0].cond,env)} then (false,found,None) else
  let good = {flag(b[2],env,'valid')} in
  let picked = if {control(b[3],'pick','chosen',env)} then Some row else chosen in
  (true,{flag(b[4],env,'found')},picked).

op src_message_return (live found:bool) =
  if live then {number(body[22].expr,env)} else {number(b[0].iftrue.block_items[-1].expr,env)}.
"""


def sender(body):
    env = {"ok": "ok", "found": "found"}
    raw = {"ok": "(b2i ok)", "found": "(b2i found)"}
    return f"""
op src_sender (read_code:int) (ok:bool) : int * bool * bool =
  if {truth(body[15].cond,{'found':'read_code'})} then
    ({number(body[15].iftrue.block_items[-1].expr,env)},false,false)
  else
    let found = read_code <> 0 in
    ({number(body[20].expr,raw)},
     {control(body[17],'keep','ct',env)}, {control(body[18],'keep','key',env)}).
"""


def receiver(body, finish):
    env = {"c.n & 1U": "oddN", "sk[0] & 240U": "high", "base_action(&c, &w.u, w.e)": "base",
           "ch_zero(&w.u)": "zeroPK", "apply_pad(&c, &w.m, &w.v, w.e, 0)": "pad",
           "encrypt(&c, w.check, key, w.pk, &w.u, &w.m)": "encok",
           "invalid": "invalid", "ok": "ok", "match": "matched", "diff": "difference"}
    return f"""
op src_receiver (oddN:bool) (high:int) (base zeroPK pad encok:bool) (difference:int) =
  let invalid = {flag(body[11],env,'invalid')} in
  let ok = {flag(body[13],env,'ok')} in
  let invalid = {flag(body[14],env,'invalid')} in
  let ok = {flag(body[16],env,'ok')} in
  let ok = {flag(body[17],env,'ok')} in
  let matched = {flag(body[20],env,'match')} in
  ({number(body[23].expr,env)},
   {control(body[21],'keep','key',env)}).

op src_checked (result:int) =
  let accepted_code = {flag(finish[4],{'status':'result','ok':'accepted_code'},'ok')} in
  {number(finish[7].expr,{'ok':'accepted_code'})}.
"""


def profiles(body):
    parts = []
    switch = body[1]
    require(code(switch.cond) == "profile", "size lookup")
    cases = switch.stmt.block_items
    require(isinstance(cases[-1], C.Default), "size fallback")
    for item in cases[:-1]:
        fields = {code(st.lvalue): const(st.rvalue)
                  for st in item.stmts if isinstance(st, C.Assignment)}
        parts.append(f"  if profile = {const(item.expr)} then "
                     f"Some ({fields['s->sk_bytes']},{fields['s->m_bytes']}) else")
    return "\nop src_profile (profile:int) : (int * int) option =\n" + "\n".join(parts) + "\n  None.\n"


def tapegate(kind, body, wrapper):
    field = "sk_bytes" if kind == "keygen" else "m_bytes"
    env = {"ch_get_sizes(profile, &s)": "status_code", "s." + field: "width",
           "(size_t) (-1)": "maxsize", "dst": "dst", "tape": "data",
           "length": "length", "cursor.left": "remaining", "ok": "result",
           f"ch_tape_{kind}_bytes(profile)": "expected"}
    gate = wrapper[3]
    enter = gate.iftrue.block_items
    require(code(enter[3].rvalue.name) == "ch_checked_" + kind, "checked API forwarding")
    return f"""
op src_{kind}_bytes (status_code maxsize width:int) =
  if {truth(body[1].cond,env)} then {number(body[1].iftrue.expr,env)} else
  if {truth(body[2].cond,env)} then {number(body[2].iftrue.expr,env)} else
  {number(body[3].expr,env)}.

op src_{kind}_gate (dst data:bool) (length expected core_result remaining:int) =
  let result = {number(change(wrapper[2],env),env)} in
  if {truth(gate.cond,env)} then
    let row_width = {number(enter[2].rvalue,env)} in
    let result = if {truth(enter[4].cond,env)}
                 then {number(change(enter[4].iftrue.block_items[-1],env),env)}
                 else core_result in
    (true,row_width,{number(wrapper[5].expr,env)})
  else (false,0,{number(wrapper[5].expr,env)}).
"""


def read_step(body):
    env = {"n":"n", "cursor->width":"width", "cursor->left":"remaining", "cursor->next":"offset"}
    return f"""
op src_read (n width remaining offset:int) =
  if {truth(body[1].cond,env)} then
    ({number(body[1].iftrue.expr,env)}, offset, remaining)
  else
    ({number(body[5].expr,env)}, {number(change(body[3],env),env)},
     {number(change(body[4],env),env)}).
"""


TARGETS = ("ch_get_sizes", "ch_keygen", "draw_message", "ch_encaps", "ch_decaps",
           "finish", "ch_tape_keygen_bytes", "ch_tape_encaps_bytes", "tape_read",
           "ch_tape_keygen", "ch_tape_encaps")


def render(fs):
    b = {name: fs[name].body.block_items for name in TARGETS}
    shapes = "\n".join(
        f"   {name} {sha256(code(fs[name]).encode()).hexdigest()}" for name in TARGETS)
    header = f"""(* Generated by extract.py. Reviewed preprocessed function syntax digests
{shapes}
*)
require import AllCore IntDiv StdOrder List KeyPool MessagePool.
import IntOrder.
"""
    defs = profiles(b["ch_get_sizes"]) + keys(b["ch_keygen"]) + messages(b["draw_message"])
    defs += sender(b["ch_encaps"]) + receiver(b["ch_decaps"], b["finish"])
    defs += read_step(b["tape_read"])
    for kind in ("keygen", "encaps"):
        defs += tapegate(kind, b[f"ch_tape_{kind}_bytes"], b[f"ch_tape_{kind}"])
    defs += """
lemma extracted_controls :
  src_count = 256 /\\ !src_initial /\\ src_key_init = (false,true,None,None).
proof. by rewrite /src_count /src_initial /src_key_init. qed.
"""
    return header, defs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="regenerate Source.ec for review")
    args = parser.parse_args()
    header, defs = render(parse(64))
    require((header, defs) == render(parse(32)), "different AST on small-limb configuration")
    source = (header + defs).encode("ascii")
    path = HERE / "Source.ec"
    if args.write:
        path.write_bytes(source)
    require(source == path.read_bytes(), "review C changes and regenerate Source.ec")
    print(f"{len(TARGETS)} C function syntax digests, both limb configurations, Source.ec SHA-256 {sha256(source).hexdigest()}")
    edits = (
        ("chord.c", "complete &= found | ok", "complete &= found & ok"),
        ("chord.c", "valid & (1U-found)", "valid & found"),
        ("chord.c", "CH_RETRY*(1-found)", "CH_RETRY*found"),
        ("chord.c", "(1U-invalid) & ok & match", "(1U-invalid) & ok"),
        ("tape/tape.c", "n > cursor->left", "n >= cursor->left"),
        ("tape/tape.c", "length == ch_tape_keygen_bytes", "length != ch_tape_keygen_bytes"),
        ("field.c", "s->m_bytes = 258", "s->m_bytes = 257"),
    )
    for edit in edits:
        bad_header, bad_defs = render(parse(64, edit))
        require(bad_header != header and bad_defs != defs, f"undetected C mutation {edit!r}")
    # An unmodeled, control-independent edit must still change a syntax digest.
    shape, same = render(parse(64, ("tape/tape.c", "memcpy(out, cursor->next, n)",
                                  "memcpy(out, cursor->next, 0)")))
    require(shape != header and same == defs, "missed change outside predicate translation")
    print("Seven expression edits changed generated terms and an eighth changed the enclosing body digest")


if __name__ == "__main__":
    main()
