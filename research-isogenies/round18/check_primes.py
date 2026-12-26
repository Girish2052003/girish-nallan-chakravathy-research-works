"""Standalone primality certificates for Round 18. Standard library only.

Run with python3 -I -S check_primes.py. See ARITHMETIC.md for the proof.
"""
from hashlib import sha256
from math import gcd, isqrt, prod


# Inclusive sieve endpoint, extra prime, expected number of factors, modulus bits.
PROFILES = {128: (379, 701, 75, 520), 192: (569, 607, 104, 777),
            256: (739, 911, 131, 1030)}


def odd_primes(limit):
    sieve = [True] * (limit + 1)
    for k in range(2, isqrt(limit) + 1):
        if sieve[k]:
            for multiple in range(k*k, limit + 1, k):
                sieve[multiple] = False
    return tuple(i for i in range(3, limit + 1, 2) if sieve[i])


def factors(label):
    stop, last, count, bits = PROFILES[label]
    primes = odd_primes(last)
    result = tuple(q for q in primes if q <= stop or q == last)
    if len(result) != count or result[-2:] != (stop, last):
        raise ValueError("unexpected prime list")
    if (4*prod(result)-1).bit_length() != bits:
        raise ValueError("unexpected modulus length")
    return result


def power(pair, exponent, n):
    """Raise x + i*y to a positive integer power modulo n, with i^2 = -1."""
    x, y = pair
    a, b = 1, 0
    while exponent > 0:
        if exponent & 1:
            a, b = (a*x - b*y) % n, (a*y + b*x) % n
        x, y = (x*x - y*y) % n, 2*x*y % n
        exponent >>= 1
    return a, b


def cofactor_powers(value, primes, n):
    """At a subtree S, value is g raised to (n+1)/product(S)."""
    if len(primes) == 1:
        yield primes[0], value
        return
    mid = len(primes) // 2
    left, right = primes[:mid], primes[mid:]
    yield from cofactor_powers(power(value, prod(right), n), left, n)
    yield from cofactor_powers(power(value, prod(left), n), right, n)


def certificate(n, primes):
    """Return primes contributing to the order bound or raise on inconclusive input."""
    if not primes or n != 4*prod(primes)-1 or n <= 1 or gcd(n, 5) != 1:
        raise ValueError("invalid modulus or unavailable witness")
    if len(set(primes)) != len(primes) or not set(primes) <= set(odd_primes(max(primes))):
        raise ValueError("expected distinct odd primes")
    inv5 = pow(5, -1, n)
    g = (3*inv5 % n, 4*inv5 % n)
    if (g[0]**2 + g[1]**2) % n != 1 or power(g, n+1, n) != (1, 0):
        raise ValueError("witness identity failed")
    counted = []
    for q, (x, y) in cofactor_powers(power(g, 4, n), primes, n):
        if gcd((x-1)**2 + y*y, n) == 1:
            counted.append(q)
    if prod(counted) <= isqrt(n) + 1:
        raise ValueError("order bound too small")
    return tuple(counted)


if __name__ == "__main__":
    for label in PROFILES:
        primes = factors(label)
        n = 4*prod(primes)-1
        counted = certificate(n, primes)
        digest = sha256(n.to_bytes((n.bit_length()+7)//8, "big")).hexdigest()
        print(f"{label} prime verified, counted {len(counted)}/{len(primes)}, "
              f"product bits {prod(counted).bit_length()}, SHA-256 {digest}")
