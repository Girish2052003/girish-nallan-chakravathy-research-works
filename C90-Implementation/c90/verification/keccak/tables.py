"""Read the two initializer tables without running any C."""
from pathlib import Path
import re

source = (Path(__file__).resolve().parents[2] / "shake.c").read_text()


def block(name, n):
    match = re.findall(r"\b" + name + rf"\[{n}\]\s*=\s*\{{(.*?)\}}\s*;", source, re.S)
    if len(match) != 1:
        raise ValueError(name)
    return match[0]


offsets = [int(x) for x in block("offsets", 25).strip().split(",")]
literal = r"(0x[0-9a-fA-F]+|[0-9]+)UL"
pair = r"\{\s*" + literal + r"\s*,\s*" + literal + r"\s*\}"
rc = block("rc", 24)
if not re.fullmatch(r"\s*" + pair + r"(?:\s*,\s*" + pair + r")*\s*", rc):
    raise ValueError("unrecognized rc syntax")
constants = [(int(hi, 0), int(lo, 0)) for lo, hi in re.findall(pair, rc)]
if len(offsets) != 25 or len(constants) != 24:
    raise ValueError("unexpected lengths")
print("import Std\n\nnamespace Chord.C90.Keccak")
print("/- Extracted from shake.c. The ordered pairs here are high then low. -/")
print("def offsets : List Nat :=\n  " + str(offsets))
print("def constants : List (Nat × Nat) := [")
print(",\n".join(f"  ({hi}, {lo})" for hi, lo in constants) + "]")
print("end Chord.C90.Keccak")
