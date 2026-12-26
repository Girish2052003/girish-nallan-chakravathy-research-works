"""Finite witness and exact integer checks for the encryption circuit lemma."""
from itertools import product
from math import prod
from unittest import TestCase

from action import _mul, _quotient
from check_primes import factors
from cycle_kem import CycleKEM
from test_small_action import DEGREES, P, killed_by, member, points, reference, velu_step


# This short public list is specific to the small field.
ADVICE = tuple(range(2, 14))
VALID = tuple(a for a in range(P) if member(a))


def scan(a, sign, ell):
    """Scan every entry. Keep the first suitable kernel for the requested sign."""
    a24 = (a+2) * pow(4, -1, P) % P
    chosen = None
    for x in ADVICE:
        symbol = pow(x**3 + a*x*x + x, (P-1)//2, P)
        kernel = _mul((x, 1), (P+1)//ell, a24, P)
        if symbol == sign % P and kernel[1] and chosen is None:
            chosen = (x, kernel)
    if chosen is None:
        raise AssertionError((a, sign, ell))
    x, kernel = chosen
    image, _ = _quotient(a, a24, ell, kernel, (x, 1), P)
    return x, image


class AdviceTests(TestCase):
    def test_list_bounds(self):
        # Original length, shortest certified by the coarse union bound,
        # reserved quotient slots per encryption, candidate inspections.
        bounds = {128: (1056, 901, 6000, 5406000),
                  192: (1570, 1341, 8320, 11157120),
                  256: (2078, 1774, 10480, 18591520)}
        for label, (original, k, slots, inspections) in bounds.items():
            primes = factors(label)
            p, n = 4*prod(primes)-1, len(primes)
            kem = CycleKEM(label)
            self.assertEqual((kem.p, kem.field.primes), (p, primes))
            for ell in primes:
                # The useful abscissa count must be integral and at least p/3.
                count, rem = divmod((p+1)*(ell-1), 2*ell)
                self.assertEqual(rem, 0)
                self.assertGreaterEqual(3*count, p)
            triples = 2*n*p
            self.assertEqual(original, 2*(p.bit_length() + (2*n).bit_length()))
            self.assertLess(triples * 2**original, 3**original)
            self.assertLess(triples * 2**k, 3**k)
            self.assertGreaterEqual(triples * 2**(k-1), 3**(k-1))
            magnitude = max(abs(z-8) for z in range(16))
            self.assertEqual(slots, (2 + 2*2*2)*n*magnitude)
            self.assertEqual(inspections, slots*k)

    def test_small_witness(self):
        self.assertEqual(len(VALID), 27)
        last = set()
        for a, sign, ell in product(VALID, (-1, 1), DEGREES):
            # Select independently by affine lifting and repeated addition.
            good = {q[0] for q in points(a, sign) if q[0] in ADVICE
                    and not killed_by(a, sign, q, (P+1)//ell)}
            self.assertTrue(good, (a, sign, ell))
            x, image = scan(a, sign, ell)
            self.assertEqual(x, min(good))
            self.assertEqual(image, velu_step(a, ell, sign))
            self.assertIn(image, VALID)
            if x == ADVICE[-1]:
                last.add((a, sign, ell))
        self.assertEqual(last, {(9, 1, 7), (40, -1, 3)})

    def test_eight_slots(self):
        # Reuse the result of each finite scan to model the slot decisions.
        # An inactive slot still has a defined quotient, including at e=0.
        images = {(a, s, ell): scan(a, s, ell)[1]
                  for a, s, ell in product(VALID, (-1, 1), DEGREES)}
        for a, ell, e in product(VALID, DEGREES, range(-8, 8)):
            current = a
            sign = -1 if e < 0 else 1
            for slot in range(8):
                candidate = images[current, sign, ell]
                if slot < abs(e):
                    current = candidate
            vector = tuple(e if q == ell else 0 for q in DEGREES)
            self.assertEqual(current, reference(a, vector), (a, ell, e))
