"""Rebuild the public Chord fixtures with the alternate Montgomery arithmetic.

Run python3 check_chord.py [128|192|256]. No fresh keys or secret inputs.
"""
import argparse
from hashlib import shake_256
import json
from math import prod
from pathlib import Path
import sys

if __name__ == "__main__" and sys.flags.isolated:
    # Isolated mode omits the script directory. Include only this directory
    # after the standard library to load the two sibling checkers.
    sys.path.append(str(Path(__file__).resolve().parent))

from check_primes import factors
from check_vectors import from_zero


def width(limit):
    return ((limit - 1).bit_length() + 7) // 8


def exponents(tape, n):
    # Hex digits expose the exact nibble order, including leading zeroes.
    return tuple(int(digit, 16) - 8 for digit in f"{tape:0{n}x}")


def folded_half(z, p):
    # Make the representative even before ordinary integer division.
    z %= p
    half = (z + (z % 2)*p) // 2
    return min(half, p - half)


def rebuild(label, *, endpoints=None):
    primes = factors(label)
    p = 4*prod(primes) - 1
    n, base = len(primes), (p+1)//2
    tapes, salts = 16**n, 2**(4*label + 1 - n)
    domain = b"SG-DIFRA/R18/Chord/v1\0" + label.to_bytes(2, "big")

    # Reduction fixes the examples only. Reconstruct from the public seed
    # without using any field from the stored record as an input.
    sw, mw = width(tapes), width(base**2)
    raw = shake_256(b"public-test-only/" + domain).digest(sw + mw)
    secret = int.from_bytes(raw[:sw], "big") % tapes
    m = int.from_bytes(raw[sw:], "big") % base**2
    a = exponents(secret, n)
    recipient = from_zero(a, primes, p)
    if recipient == 0:
        raise ValueError("inadmissible public fixture recipient")
    pk = min(recipient, p - recipient).to_bytes(width(base), "big")
    message = m.to_bytes(mw, "big")
    suffix = pk + message
    coins = shake_256(domain + b"G" + suffix).digest(width(tapes*salts))
    tape, salt = divmod(int.from_bytes(coins, "big") % (tapes*salts), salts)
    b = exponents(tape, n)
    sender = from_zero(b, primes, p)
    v_public = min(sender, p - sender)

    # Compute the two oriented endpoints directly from the known vectors.
    # Neither party's public lift nor its choice of sign enters this path.
    u = from_zero([x+y for x, y in zip(a, b)], primes, p)
    v = from_zero([x-y for x, y in zip(a, b)], primes, p)
    if endpoints is not None:
        # Public examples only. Record the signed inputs and unfolded outputs
        # of the action so another runtime can check the entire wire layer.
        endpoints["a"] = bytes(x % 256 for x in a).hex()
        endpoints["b"] = bytes(x % 256 for x in b).hex()
        for name, value in (("recipient", recipient), ("sender", sender),
                            ("sum", u), ("difference", v)):
            endpoints[name] = value.to_bytes(width(p), "big").hex()
    high, low = divmod(m, base)
    d0 = (high + folded_half(u + v, p)) % base
    d1 = (low + folded_half(u - v, p)) % base
    packed = salt*base**3 + v_public*base**2 + d0*base + d1
    ct = packed.to_bytes(width(salts*base**3), "big")
    key = shake_256(domain + b"H" + suffix).digest(32)
    return dict(label=label, sk=secret.to_bytes(sw, "big").hex(), pk=pk.hex(),
                m=message.hex(), ct=ct.hex(), key=key.hex())


def unique_fields(pairs):
    record = dict(pairs)
    if len(record) != len(pairs):
        raise ValueError("duplicate fixture field")
    return record


def verify(label, *, endpoints=None):
    path = Path(__file__).with_name(f"chord_{label}.json")
    saved = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_fields)
    expected = rebuild(label, endpoints=endpoints)
    if not isinstance(saved, dict) or saved.keys() != expected.keys():
        raise ValueError(f"{path.name} has unexpected fields")
    for field, value in expected.items():
        if type(saved[field]) is not type(value) or saved[field] != value:
            raise ValueError(f"{path.name} mismatch in {field}")
    print(f"{path.name} OK", flush=True)


if __name__ == "__main__":
    labels = (128, 192, 256)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=int, nargs="?", choices=labels)
    selected = parser.parse_args().profile
    table = json.loads(Path(__file__).with_name("chord_endpoints.json").read_bytes(),
                       object_pairs_hook=unique_fields)
    if not isinstance(table, dict) or set(table) != set(map(str, labels)):
        raise ValueError("unexpected endpoint profiles")
    for label in labels if selected is None else (selected,):
        endpoints = {}
        verify(label, endpoints=endpoints)
        if endpoints != table[str(label)]:
            raise ValueError(f"{label} public action input or endpoint mismatch")
        print(f"{label} public action inputs and endpoints OK", flush=True)
