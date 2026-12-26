"""Variable-time CSIDH reference arithmetic. Operate on validated inputs only.

All projective pairs are x-coordinates (X : Z), with Z=0 at infinity.
This is a research implementation, unsuitable for protecting secrets.
"""
from math import gcd, isqrt, prod
from secrets import randbelow


def _prime(n):
    return n >= 3 and n % 2 == 1 and all(n % d for d in range(3, isqrt(n) + 1, 2))


def _trace(a, k, p):
    """Trace of the kth power of a determinant-one matrix of trace a."""
    u, v = 2, a
    for bit in bin(k)[2:]:
        cross = (u * v - a) % p
        if bit == '0':
            u, v = (u * u - 2) % p, cross
        else:
            u, v = cross, (v * v - 2) % p
    return u


def certify(primes, a):
    """Verify an elementary p+1 order certificate. See ARITHMETIC.md."""
    if len(set(primes)) != len(primes) or not all(map(_prime, primes)):
        return False
    p = 4 * prod(primes) - 1
    if gcd(a * a - 4, p) != 1 or _trace(a, p + 1, p) != 2:
        return False
    order_factor = 1
    for ell in reversed(primes):
        if gcd(_trace(a, (p + 1) // ell, p) - 2, p) == 1:
            order_factor *= ell
            if order_factor > isqrt(p) + 1:
                return True
    return False


def _dbl(point, a24, p):
    x, z = point
    u, v = (x + z)**2 % p, (x - z)**2 % p
    delta = u - v
    return u * v % p, delta * ((v + a24 * delta) % p) % p


def _add(left, right, diff, p):
    x, z = left
    y, w = right
    dx, dz = diff
    u = (x + z) * (y - w) % p
    v = (x - z) * (y + w) % p
    return dz * ((u + v)**2 % p) % p, dx * ((u - v)**2 % p) % p


def _mul(point, k, a24, p):
    """Montgomery ladder for k >= 1."""
    if not point[1] or k == 1:
        return point
    if not point[0]:
        return point if k % 2 else (1, 0)
    left, right = point, _dbl(point, a24, p)
    for bit in bin(k)[3:]:
        both = _add(left, right, point, p)
        if bit == '0':
            left, right = _dbl(left, a24, p), both
        else:
            left, right = both, _dbl(right, a24, p)
    return left


def _quotient(a, a24, ell, kernel, point, p):
    """Odd Montgomery isogeny, evaluating the image of one auxiliary point."""
    # The Edwards ratio d=(A-2)/(A+2) has image d^ell (prod (X-Z)/(X+Z))^8.
    minus = plus = num = den = 1
    x, z = point
    u, v = x + z, x - z
    prev, cur = kernel, _dbl(kernel, a24, p)
    for i in range(1, (ell + 1) // 2):
        if i == 1:
            r, s = prev
        else:
            r, s = cur
            if i < (ell - 1) // 2:
                prev, cur = cur, _add(cur, kernel, prev, p)
        m, n = r - s, r + s
        minus, plus = minus * m % p, plus * n % p
        h, k = u * m % p, v * n % p
        num, den = num * (h + k) % p, den * (h - k) % p
    d1 = pow(a - 2, ell, p) * pow(minus, 8, p) % p
    d2 = pow(a + 2, ell, p) * pow(plus, 8, p) % p
    image_a = 2 * (d2 + d1) * pow(d2 - d1, -1, p) % p
    return image_a, (x * (num * num % p) % p, z * (den * den % p) % p)


class Field:
    """Fixed p=4*product(primes)-1. The caller supplies certified parameters."""
    def __init__(self, primes):
        self.primes = tuple(primes)
        self.p = 4 * prod(self.primes) - 1
        self.width = (self.p.bit_length() + 7) // 8
        self.inv4 = (self.p + 1) // 4

    def valid(self, a):
        """Prove the group order by accumulating verified prime divisors."""
        p = self.p
        if type(a) is not int or not 0 <= a < p or pow(a*a - 4, (p-1)//2, p) != p-1:
            return False
        a24 = (a + 2) * self.inv4 % p
        missing = set(self.primes)
        bound = 1

        def collect(point, primes):
            nonlocal bound
            if not point[1] or bound * bound > 4*p:
                return
            if len(primes) == 1:
                ell = primes[0]
                if not point[0]:
                    raise ArithmeticError("unexpected two-torsion")
                missing.remove(ell)
                bound *= ell
                return
            mid = len(primes) // 2
            left, right = primes[:mid], primes[mid:]
            collect(_mul(point, prod(left), a24, p), right)
            if bound * bound <= 4*p:
                collect(_mul(point, prod(right), a24, p), left)

        # A nonzero x lies on the curve or its twist. Both give divisors
        # of the curve order once the point has been killed by p+1.
        for x in range(2, p):
            if _mul((x, 1), p+1, a24, p)[1]:
                return False
            point = _mul((x, 1), 4*bound, a24, p)
            collect(point, sorted(missing))
            if bound * bound > 4*p:
                return True
        return False

    def act(self, a, exponents):
        """Class action on a valid input. Point choices do not affect the result."""
        p = self.p
        e = list(exponents)
        if len(e) != len(self.primes) or not all(type(v) is int for v in e):
            raise ValueError("invalid action vector")
        while any(e):
            x = 1 + randbelow(p-1)
            symbol = pow(x * (x*x + a*x + 1) % p, (p-1)//2, p)
            sign = 1 if symbol == 1 else -1
            indices = [i for i, exponent in enumerate(e) if sign * exponent > 0]
            if not indices:
                continue
            indices = sorted(indices, key=lambda i: -abs(e[i]))[:24]
            k = prod(self.primes[i] for i in indices)
            a24 = (a+2) * self.inv4 % p
            point = _mul((x, 1), (p+1)//k, a24, p)
            for i in indices:
                if not point[1]:
                    break
                ell = self.primes[i]
                k //= ell
                kernel = _mul(point, k, a24, p)
                if not kernel[1]:
                    # The ell component was absent, so dropping ell is safe.
                    continue
                a, point = _quotient(a, a24, ell, kernel, point, p)
                a24 = (a+2) * self.inv4 % p
                e[i] -= sign
        return a
