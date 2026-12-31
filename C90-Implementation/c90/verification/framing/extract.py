"""Copy definitions and expose the induction boundary of draw_message."""
from pathlib import Path
import re
import sys

source = (Path(__file__).resolve().parents[2] / "chord.c").read_bytes()
for group, names in [
    ("SELECTION", ("pick", "below")),
    ("OPERATIONS", ("message", "exponents", "hash", "encrypt", "draw_message", "unpack")),
]:
    sys.stdout.buffer.write(("#ifdef " + group + "\n").encode())
    for name in names:
        starts = list(re.finditer(rb"^static (?:unsigned|int|void) " + name.encode() + rb"\(", source, re.M))
        if len(starts) != 1:
            raise ValueError(name)
        start = starts[0].start()
        body = source[start:source.index(b"\n}\n", start) + 3]
        if body.count(b"{") != body.count(b"}"):
            raise ValueError(name)
        if name == "draw_message":
            loop = b"    for (i = 0; i < 256; ++i) {"
            step = (b"    at_head(chosen, bound, n, mask, &found);\n"
                    b"    i = iteration;\n"
                    b"    if (i < 256) {")
            if body.count(loop) != 1 or step in body:
                raise ValueError("unexpected draw loop")
            lifted = body.replace(loop, step)
            if lifted.replace(step, loop) != body:
                raise ValueError("nonreversible extraction")
            body = lifted
        sys.stdout.buffer.write(body)
    sys.stdout.buffer.write(b"#endif\n")
