"""Cross-check the standalone field certificates against the live parameters."""
import unittest
from itertools import combinations
from math import gcd, isqrt, prod

from action import _trace, certify
from check_primes import PROFILES, certificate, cofactor_powers, factors, power
from cycle_kem import CycleKEM


class PrimeTests(unittest.TestCase):
    def test_profile_certificates(self):
        omitted = {128: {5}, 192: {3, 29, 113}, 256: {59}}
        for label in PROFILES:
            with self.subTest(label=label):
                kem = CycleKEM(label)
                primes = factors(label)
                self.assertEqual(primes, kem.field.primes)
                n = 4*prod(primes)-1
                self.assertEqual(n, kem.p)
                self.assertTrue(certify(primes, 6))
                counted = certificate(n, primes)
                self.assertEqual(set(primes) - set(counted), omitted[label])
                self.assertGreater(prod(counted), isqrt(n) + 1)

    def test_all_cofactor_traces(self):
        # The real part times two gives the trace of a norm-one element.
        # Compare every leaf against a fresh integer recurrence from action.py.
        for label in PROFILES:
            primes = factors(label)
            n = 4*prod(primes)-1
            u = pow(5, -1, n)
            g = (3*u % n, 4*u % n)
            leaves = list(cofactor_powers(power(g, 4, n), primes, n))
            self.assertEqual(tuple(q for q, _ in leaves), primes)
            counted = []
            for q, (x, y) in leaves:
                trace = _trace(6*u % n, (n+1)//q, n)
                self.assertEqual((x*x + y*y) % n, 1)
                self.assertEqual(2*x % n, trace)
                if gcd(2 - trace, n) == 1:
                    counted.append(q)
            self.assertEqual(tuple(counted), certificate(n, primes))

    def test_small_products_by_trial_division(self):
        # Independent oracle for the 286 products of three odd primes up to 43.
        small = (3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43)
        results = []
        for primes in combinations(small, 3):
            n = 4*prod(primes)-1
            prime = all(n % d for d in range(2, isqrt(n)+1))
            try:
                certificate(n, primes)
            except ValueError:
                accepted = False
            else:
                accepted = True
            original = certify(primes, 6)
            if accepted or original:
                self.assertTrue(prime, primes)
            results.append(accepted)
        self.assertEqual((len(results), sum(results)), (286, 62))

    def test_small_controls(self):
        self.assertEqual(certificate(419, (3, 5, 7)), (5, 7))
        for n, primes in ((299, (3, 5, 5)), (1403, (3, 9, 13)),
                          (779, (3, 5, 13)), (419, (3, 5, 11))):
            with self.subTest(n=n), self.assertRaises(ValueError):
                certificate(n, primes)
        # 83 is prime. An insufficient witness must remain inconclusive.
        with self.assertRaisesRegex(ValueError, "order bound too small"):
            certificate(83, (3, 7))


if __name__ == "__main__":
    unittest.main()
