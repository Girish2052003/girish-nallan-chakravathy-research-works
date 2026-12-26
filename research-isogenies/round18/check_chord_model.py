"""Check the Chord SMT-LIB obligations with the system Z3 shared library."""
from ctypes import CDLL, c_char_p, c_void_p
from ctypes.util import find_library
from pathlib import Path


def solve(model):
    name = find_library("z3")
    if not name:
        raise SystemExit("Install the Z3 shared library or run z3 -smt2 chord_agreement.smt2")
    z3 = CDLL(name)
    z3.Z3_mk_config.restype = c_void_p
    z3.Z3_del_config.argtypes = [c_void_p]
    z3.Z3_del_config.restype = None
    z3.Z3_mk_context.argtypes = [c_void_p]
    z3.Z3_mk_context.restype = c_void_p
    z3.Z3_del_context.argtypes = [c_void_p]
    z3.Z3_del_context.restype = None
    z3.Z3_eval_smtlib2_string.argtypes = [c_void_p, c_char_p]
    z3.Z3_eval_smtlib2_string.restype = c_char_p
    z3.Z3_get_full_version.restype = c_char_p
    print(z3.Z3_get_full_version().decode())
    config = z3.Z3_mk_config()
    try:
        ctx = z3.Z3_mk_context(config)
    finally:
        z3.Z3_del_config(config)
    try:
        return z3.Z3_eval_smtlib2_string(ctx, model).decode()
    finally:
        z3.Z3_del_context(ctx)


def check(output):
    proofs = "T1 T2 T3a T3b T4 T5 T6 T7 T8".split()
    controls = ["C1", "C2"]
    lines = output.splitlines()
    if len(lines) != 2 * (len(proofs) + len(controls)):
        raise ValueError("Unexpected number of solver output lines")
    for label, title, result in zip(proofs + controls, lines[::2], lines[1::2]):
        expected = "unsat" if label in proofs else "sat"
        if not title.startswith(label + " ") or result != expected:
            raise ValueError(f"Expected {label} {expected}, got {title!r} {result!r}")


if __name__ == "__main__":
    output = solve(Path(__file__).with_name("chord_agreement.smt2").read_bytes())
    print(output, end="")
    check(output)
