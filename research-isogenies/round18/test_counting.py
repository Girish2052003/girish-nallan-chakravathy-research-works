"""Finite models for the sampling, spread and circuit lemmas."""
from itertools import product
from unittest import TestCase

from action import Field
from check_vectors import from_zero
from test_small_action import DEGREES, P, killed_by, member, points, reference


class CountingTests(TestCase):
    def test_kernel_abscissa_counts(self):
        for a in range(P):
            if not member(a):
                continue
            for sign in (-1, 1):
                # Compute cofactor multiples independently in affine coordinates.
                curve = tuple(points(a, sign))
                for ell in DEGREES:
                    cofactor = (P + 1) // ell
                    survivors = {point[0] for point in curve
                                 if not killed_by(a, sign, point, cofactor)}
                    self.assertEqual(len(survivors), (P+1-cofactor)//2)
                    self.assertGreaterEqual(3*len(survivors), P)

    def test_low_bits(self):
        # Every possible collection of high nibble bits for one vector.
        hist = {}
        for prefix in product(range(-8, 8, 2), repeat=3):
            values = [reference(0, tuple(x+y for x, y in zip(prefix, low)))
                      for low in product(range(2), repeat=3)]
            self.assertEqual(len(set(values)), 8)
            signs = [min(a, P-a) for a in values]
            self.assertLessEqual(max(signs.count(a) for a in set(signs)), 2)
            for x in signs:
                hist[x] = hist.get(x, 0) + 1
        self.assertEqual(sum(hist.values()), 16**3)
        self.assertLessEqual(max(hist.values()) * 4, 16**3)

    def test_three_evaluators(self):
        field = Field(DEGREES)
        for vector in product(range(-3, 4), repeat=3):
            expected = reference(0, vector)
            self.assertEqual(from_zero(vector, DEGREES, P), expected)
            self.assertEqual(field.act(0, vector), expected)
