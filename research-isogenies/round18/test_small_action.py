"""Independent arithmetic checks for the tiny p = 419 field only.

Use affine points, the original Vélu sums and direct point counts. No x-only
formulas, point sampling or production parameter tables enter the reference.
"""

import unittest
from functools import lru_cache
from itertools import product

from action import Field


P = 419
DEGREES = (3, 5, 7)
ROOTS = {}
for y in range(P):
    ROOTS.setdefault(y * y % P, []).append(y)


def points(a, sign=1):
    # sign * y² = x³ + a x² + x. For sign = -1, the corresponding
    # original y-coordinate is i*y with i² = -1 in the quadratic extension.
    for x in range(P):
        for y in ROOTS.get(sign * x * (x * x + a * x + 1) % P, ()):
            yield x, y


def member(a):
    # One rational point of order two and P + 1 points including infinity.
    return (a * a - 4) % P not in ROOTS and sum(1 for _ in points(a)) == P


def add(a, sign, left, right):
    if left is None:
        return right
    if right is None:
        return left
    x, y = left
    u, v = right
    if x == u:
        if (y + v) % P == 0:
            return None
        slope = (3 * x * x + 2 * a * x + 1) * pow(2 * sign * y, -1, P) % P
    else:
        slope = (v - y) * pow(u - x, -1, P) % P
    z = (sign * slope * slope - a - x - u) % P
    return z, (slope * (x - z) - y) % P


def killed_by(a, sign, point, degree):
    total = None
    for _ in range(degree):
        total = add(a, sign, total, point)
    return total is None


@lru_cache(maxsize=None)
def velu_step(a, degree, sign):
    """Evaluate a quotient directly on the selected Frobenius eigenspace."""
    curve = tuple(points(a, sign))
    kernel = {q for q in curve if killed_by(a, sign, q, degree)}
    if len(kernel) != degree - 1:
        raise AssertionError("Unexpected torsion in the fixture")

    def image(point):
        x, y = point
        for q in kernel:
            u, v = add(a, sign, point, q)
            x += u - q[0]
            y += v - q[1]
        return x % P, y % P

    # Move the image of (0,0) to (0,0). Recover alpha and beta in
    # sign * Y² = X³ + alpha X² + beta X by checking all image points.
    shift, height = image((0, 0))
    if height:
        raise AssertionError("Image of two-torsion should have height zero")
    samples = []
    for point in curve:
        if point not in kernel:
            u, v = image(point)
            x = (u - shift) % P
            if x:
                samples.append((x, (sign * v * v - x**3) * pow(x, -1, P) % P))
            elif v:
                raise AssertionError("Invalid image over the shifted origin")
    x, y = samples[0]
    u, v = next(pair for pair in samples if pair[0] != x)
    alpha = (v - y) * pow(u - x, -1, P) % P
    beta = (y - alpha * x) % P
    if any((alpha * u + beta - v) % P for u, v in samples):
        raise AssertionError("Image points disagree on the quotient equation")

    # X = r x', Y = sqrt(r)^3 y'. Choose the unique square root r of beta
    # that is itself a square, so the model change is defined over F_P.
    (r,) = (s for s in ROOTS[beta] if s in ROOTS and s != 0)
    return alpha * pow(r, -1, P) % P


def reference(a, exponents):
    for degree, exponent in zip(DEGREES, exponents):
        for _ in range(abs(exponent)):
            a = velu_step(a, degree, 1 if exponent > 0 else -1)
    return a


class SmallActionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.field = Field(DEGREES)
        cls.valid = tuple(a for a in range(P) if member(a))

    def test_domain_by_point_count(self):
        self.assertEqual(self.field.p, P)
        self.assertEqual(len(self.valid), 27)
        for a in range(P):
            with self.subTest(a=a):
                self.assertEqual(self.field.valid(a), a in self.valid)

    def test_affine_velu(self):
        vectors = list(product((-1, 0, 1), repeat=3)) + [(2, -3, 4), (-2, 3, -4)]
        for a in self.valid:
            for vector in vectors:
                with self.subTest(a=a, vector=vector):
                    expected = reference(a, vector)
                    self.assertIn(expected, self.valid)
                    reverse = tuple(-e for e in vector)
                    self.assertEqual(reference(expected, reverse), a)
                    self.assertEqual(reference(-a % P, reverse), -expected % P)
                    self.assertEqual(self.field.act(a, vector), expected)


if __name__ == "__main__":
    unittest.main()
