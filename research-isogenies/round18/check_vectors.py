"""Rebuild Round 18 public fixtures with a second quotient and transcript.

Run 'python3 check_vectors.py 128' for one fixture or omit the label for all.
The verifier uses only the standard library, including SHAKE256. This slow,
variable-time check uses public demo tapes exclusively.
"""
import argparse
import json
from hashlib import shake_256
from math import isqrt, prod
from pathlib import Path


PARAMS = {128: (379, 701), 192: (569, 607), 256: (739, 911)}


def double(point, a, p):
    """x(2P) in homogeneous coordinates using the curve coefficient directly."""
    x, z = point
    xx, xz, zz = x*x % p, x*z % p, z*z % p
    return (xx-zz)**2 % p, 4*xz*((xx + a*xz + zz) % p) % p


def add_known_difference(left, right, difference, p):
    """Obtain x(P+Q) given x(P-Q) finite and nonzero."""
    x, z = left
    u, v = right
    dx, dz = difference
    top, bottom = (x*u - z*v) % p, (x*v - z*u) % p
    return dz*(top**2 % p) % p, dx*(bottom**2 % p) % p


def multiple(point, scalar, a, p):
    """x(kP) for public fixture scalars, starting from infinity and P."""
    if scalar < 0:
        raise ValueError("expected nonnegative scalar")
    infinity = (1, 0)
    if point[1] == 0 or scalar == 0:
        return infinity
    if point[0] == 0:  # (0,0) on the curve has order two.
        return point if scalar % 2 else infinity
    pair = [infinity, point]
    for bit in range(scalar.bit_length()-1, -1, -1):
        selected = (scalar >> bit) & 1
        # The pair holds consecutive multiples indexed by the prefix read.
        pair[1-selected] = add_known_difference(pair[0], pair[1], point, p)
        pair[selected] = double(pair[selected], a, p)
    return pair[0]


def step(a, ell, kernel, point, p):
    """CSIDH, p. 26, tau(A - 3 sigma), https://joostrenes.nl/publications/csidh.pdf"""
    # One representative (u:v) of each +/- pair in the nonzero kernel.
    # U = product u, V = product v, C/U = sum v/u, D/V = sum u/v.
    U = V = 1
    C = D = 0
    x, z = point
    num = den = 1
    prev, current = None, kernel
    for i in range(1, (ell + 1) // 2):
        u, v = current
        C, D = (C*u + U*v) % p, (D*v + V*u) % p
        U, V = U*u % p, V*v % p
        num = num * ((x*u - z*v) % p) % p
        den = den * ((x*v - z*u) % p) % p
        if i < (ell - 1) // 2:
            nxt = double(kernel, a, p) if i == 1 else add_known_difference(current, kernel, prev, p)
            prev, current = current, nxt

    # tau = (U/V)^2, sigma = 2(D/V - C/U). Clear denominators once.
    target = U * (a*U*V - 6*(U*D - C*V)) * pow(V**3, -1, p) % p
    return target, (x * num**2 % p, z * den**2 % p)


def positive(a, counts, primes, p):
    """Apply rational-kernel steps in deterministic batches."""
    remaining = dict(zip(primes, counts))
    while any(remaining.values()):
        degrees = sorted(remaining, key=lambda q: (remaining[q], q), reverse=True)
        batch = [ell for ell in degrees[:16] if remaining[ell]]
        k = prod(batch)
        for x in range(2, p):
            if pow((x**3 + a*x*x + x) % p, (p-1)//2, p) == 1:
                point = multiple((x, 1), (p+1)//k, a, p)
                if point[1]:
                    break
        else:
            raise ArithmeticError("No rational point for the public fixture")
        for ell in batch:
            k //= ell
            kernel = multiple(point, k, a, p)
            if kernel[1]:
                a, point = step(a, ell, kernel, point, p)
                remaining[ell] -= 1
    return a


def from_zero(vector, primes, p):
    # For negative steps, twist, use the rational kernel, then twist back.
    a = positive(0, [max(0, e) for e in vector], primes, p)
    return -positive(-a % p, [max(0, -e) for e in vector], primes, p) % p


def split(tape):
    high, low = zip(*(divmod(b, 16) for b in tape))
    return [h-8 for h in high], [l-8 for l in low]


def encode(vectors, primes, p):
    a, b = (from_zero(v, primes, p) for v in vectors)
    radix = (p+1)//2
    width = ((radix**2 - 1).bit_length() + 7)//8
    return (min(a, p-a)*radix + min(b, p-b)).to_bytes(width, "big")


def projection(rows, cols, r, primes, p):
    # All eight actions begin at zero, with the original signed exponents.
    # Changing a row or column lift swaps u and v in exactly two cells,
    # preserving the product of differences.
    cycle, value, degree = 1, 0, 1
    for row in rows:
        for col in cols:
            u = from_zero([a+b for a, b in zip(row, col)], primes, p)**2 % p
            v = from_zero([a-b for a, b in zip(row, col)], primes, p)**2 % p
            cycle = cycle * (u-v) % p
            value += (u+v)*pow(r, degree, p) + u*v*pow(r, degree+1, p)
            degree += 2
    return (cycle + value) % p


def verify(label):
    fixture = Path(__file__).with_name(f"vector_{label}.json")
    saved = json.loads(fixture.read_text(encoding="utf-8"))
    high, last = PARAMS[label]
    primes = [n for n in range(3, high+1) if all(n % d for d in range(2, isqrt(n)+1))]
    primes.append(last)
    p = 4*prod(primes) - 1
    n, w, salt = len(primes), (p.bit_length()+7)//8, label//2
    domain = b"SG-DIFRA/R18/Cycle/v1\0" + label.to_bytes(2, "big")
    raw = shake_256(b"public-test-only/" + domain).digest(n+w)
    sk = raw[:n]
    m = int.from_bytes(raw[n:], "big") % p
    rows = split(sk)
    pk = encode(rows, primes, p)
    message = pk + m.to_bytes(w, "big")
    coins = shake_256(domain + b"G" + message).digest(n+salt)
    cols, challenge = split(coins[:n]), coins[n:]
    ephemeral = encode(cols, primes, p)
    mask = projection(rows, cols, int.from_bytes(challenge, "big"), primes, p)
    ct = ephemeral + challenge + ((m+mask) % p).to_bytes(w, "big")
    key = shake_256(domain + b"H" + message).digest(32)
    actual = dict(label=label, sk=sk.hex(), pk=pk.hex(), m=hex(m), ct=ct.hex(), key=key.hex())
    if not isinstance(saved, dict) or saved.keys() != actual.keys():
        raise ValueError(f"{fixture.name} has unexpected fields")
    for field, expected in actual.items():
        if type(saved[field]) is not type(expected) or saved[field] != expected:
            raise ValueError(f"{fixture.name} mismatch in {field}")
    print(f"{fixture.name} OK", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=int, nargs="?", choices=PARAMS)
    selected = parser.parse_args().profile
    for label in ([selected] if selected else PARAMS):
        verify(label)
