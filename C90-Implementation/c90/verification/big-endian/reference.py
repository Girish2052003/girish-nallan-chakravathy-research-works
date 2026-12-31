#!/usr/bin/env python3
"""Build a reference byte transcript independent of the C code and headers."""
import hashlib
import math
import sys

# Profile, largest consecutive odd prime, final prime and four API sizes.
PROFILES = (
    (0, 5, 7, 1, 2, 4, 2),
    (128, 379, 701, 65, 38, 250, 130),
    (192, 569, 607, 97, 52, 374, 194),
    (256, 739, 911, 129, 66, 498, 258),
)


def be(x, width):
    return x.to_bytes(width, "big")


def pattern(i, seed):
    return (73 * i + (i * i // 8) + 19 + seed) % 256


def degrees(top, last):
    return [i for i in range(3, top + 1, 2)
            if all(i % j for j in range(2, math.isqrt(i) + 1))] + [last]


def context(t, top, last, pk, sk, ct, msg):
    """Emit expected sizes, modulus, normalized field and point-seed values."""
    primes = degrees(top, last)
    p = 4 * math.prod(primes) - 1
    bits = p.bit_length()
    width = (bits + 7) // 8
    for x in (t, len(primes), pk, sk, ct, msg, 2 * sk, 256 * msg, width):
        yield be(x, 4)
    yield be(p, width)

    y = int.from_bytes(bytes(pattern(i, t) for i in range(1, width)), "big") | 1
    for x in (0, p - 1, y):
        yield be(x, width)
        label = b"Chord/pair/v1\0" + be(t, 2) + be(x, width)
        for step in (0, 1, 255, 256, 335):
            digest = hashlib.shake_256(label + be(step, 2)).digest(width)
            value = int.from_bytes(digest, "big") % (1 << (bits - 1))
            yield be(max(value, 2), width)

    x = p - 1
    for z in (x + y, y - x, x * y, y**2, y * pow(2, -1, p), pow(y, -1, p)):
        yield be(z % p, width)


def wire(t, top, last, pk, _sk, ct, msg):
    """Boundary case with maximal salt, coefficient 2, x = B - 1 and y = 2."""
    primes = degrees(top, last)
    base = 2 * math.prod(primes)
    n = len(primes)
    p = 2 * base - 1
    bits = 4 * t + 1 - n if t else 8
    salt = (1 << bits) - 1
    x, y = base - 1, 2
    body = x * base + y
    yield be((salt * base + 2) * base**2 + body, ct)
    yield be(salt, ct)
    yield be(2, pk) + be(x, pk) + be(y, pk)
    yield be(body, msg)
    for z in ((x + y) % base, (x - y) % base, x, min(base, p - base)):
        yield be(z, pk)
    prefix = b"SG-DIFRA/R18/Chord/v1\0" + be(t, 2)
    data = be(x, pk) + be(body, msg)
    raw = hashlib.shake_256(prefix + b"G" + data).digest((4 * n + bits + 7) // 8)
    yield raw
    yield hashlib.shake_256(prefix + b"H" + data).digest(32)
    word = int.from_bytes(raw, "big") >> bits
    yield bytes((word >> (4 * j)) & 15 for j in range(n - 1, -1, -1))


def transcript(tiny):
    for n in range(500):
        yield bytes(pattern(i, n) for i in range(max(n - 129, 0), n))
    for n in (0, 1, 31, 32, 64, 129, 135, 136, 137, 255, 272, 498):
        data = bytes(pattern(i, 255) for i in range(n))
        yield hashlib.shake_256(data).digest(280)
    for row in PROFILES[1:]:
        yield from context(*row)
    if tiny:
        yield from context(*PROFILES[0])
        # Published tiny example. Recompute the key hash from the input bytes.
        pk, sk, msg, ct = map(bytes.fromhex, ("9e", "0988", "ac42", "0928b6f2"))
        frame = b"SG-DIFRA/R18/Chord/v1\0" + be(0, 2) + b"H" + pk + msg
        key = hashlib.shake_256(frame).digest(32)
        yield 2 * (pk + sk + ct + key + key)
        for row in PROFILES:
            yield from wire(*row)


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("production", "tiny"):
        raise SystemExit("usage: reference.py production|tiny")
    sys.stdout.buffer.writelines(transcript(sys.argv[1] == "tiny"))
