"""Copy the identified definitions, including the complete API bodies."""
from pathlib import Path
import re
import sys

c = (Path(__file__).resolve().parents[2] / "chord.c").read_bytes()
for name in ("output", "pick", "keep", "exponents", "ch_keygen", "ch_encaps", "ch_decaps"):
    signature = rb"^(?:static void|int) " + name.encode() + rb"\("
    hits = list(re.finditer(signature, c, re.M))
    if len(hits) != 1:
        raise ValueError(name)
    start = hits[0].start()
    end = c.index(b"\n}\n", start) + 3
    body = c[start:end]
    if body.count(b"{") != body.count(b"}"):
        raise ValueError("unbalanced definition")
    sys.stdout.buffer.write(body + b"\n")
