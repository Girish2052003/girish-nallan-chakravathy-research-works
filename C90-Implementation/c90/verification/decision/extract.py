"""Pin every C body between the abstract primitive operations."""
from pathlib import Path
import re
import sys

c = (Path(__file__).resolve().parents[2] / "chord.c").read_bytes()
for name in ("output", "keep", "message", "exponents", "hash", "encrypt", "ch_encaps", "ch_decaps"):
    hits = list(re.finditer(rb"^(?:static void|static int|int) " + name.encode() + rb"\(", c, re.M))
    if len(hits) != 1:
        raise ValueError(name)
    start = hits[0].start()
    body = c[start:c.index(b"\n}\n", start) + 3]
    if body.count(b"{") != body.count(b"}"):
        raise ValueError(name)
    sys.stdout.buffer.write(body + b"\n")
