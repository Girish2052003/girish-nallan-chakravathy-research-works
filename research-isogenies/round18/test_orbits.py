"""Finite checks for the formal four-cell polynomial in PROBLEM.md.

No curve action, key generation or prediction experiment is involved.
"""
from collections import Counter
from itertools import product
from math import comb, prod
from unittest import TestCase

from cycle_kem import CycleKEM, invariant, project


def component(start, swap):
    """Traverse the two row and two column generators directly."""
    found = {start}
    pending = [start]
    while pending:
        a, b, c, d = pending.pop()
        for neighbor in ((swap[a], swap[b], c, d),
                         (a, b, swap[c], swap[d]),
                         (swap[a], b, swap[c], d),
                         (a, swap[b], c, swap[d])):
            if neighbor not in found:
                found.add(neighbor)
                pending.append(neighbor)
    return found


def histogram(q):
    """Count orbits by the number of cells containing unequal values."""
    unequal = comb(q, 2)
    return Counter({k: comb(4, k) * q**(4-k) * unequal**k * (2 if k == 4 else 1)
                    for k in range(5)})


def direct(cells, r, p):
    """The displayed sum of powers, independent of the coefficient builder."""
    value = prod(u-v for u, v in cells)
    for i, (u, v) in enumerate(cells):
        value += (u + v)*pow(r, 2*i+1, p) + u*v*pow(r, 2*i+2, p)
    return value % p


class OrbitTests(TestCase):
    def test_components(self):
        for q in (3, 5):
            # One digit per ordered pair. The traversal uses no parity rule
            # or coefficient data to decide whether two arrays are connected.
            base = q*q
            cells = list(product(range(q), repeat=2))
            swap = [v*q + u for u, v in cells]
            visited = bytearray(base**4)
            labels = set()
            counts = Counter()
            for index, start in enumerate(product(range(base), repeat=4)):
                if visited[index]:
                    continue
                group = component(start, swap)
                k = sum(cells[e][0] != cells[e][1] for e in start)
                self.assertEqual(len(group), 2**min(k, 3))
                counts[k] += 1
                features = invariant([cells[e] for e in start], q)
                self.assertNotIn(features, labels)
                labels.add(features)
                for a, b, c, d in group:
                    position = ((a*base+b)*base+c)*base+d
                    self.assertFalse(visited[position])
                    visited[position] = 1
                    self.assertEqual(invariant((cells[a], cells[b], cells[c], cells[d]), q),
                                     features)
                self.assertTrue(visited[index])
            self.assertEqual(sum(visited), q**8)
            self.assertEqual(counts, histogram(q))
            self.assertEqual(8*len(labels), q**8 + 6*q**6 + q**4)

    def test_polynomial_grid(self):
        # Both formulas are multilinear in the eight cell entries and have
        # challenge degree <= 8. This Cartesian grid determines either one.
        for label in (128, 192, 256):
            p = CycleKEM(label).p
            for entries in product((0, 1), repeat=8):
                cells = tuple(zip(entries[::2], entries[1::2]))
                coefficients = invariant(cells, p)
                self.assertEqual(len(coefficients), 9)
                for r in range(9):
                    self.assertEqual(project(coefficients, r, p), direct(cells, r, p),
                                     (label, entries, r))

    def test_discriminant_grid(self):
        # Each side of the defining relation has individual degree <= 2.
        for label in (128, 192, 256):
            p = CycleKEM(label).p
            for entries in product((0, 1, p-1), repeat=8):
                cells = tuple(zip(entries[::2], entries[1::2]))
                cycle, *pairs = invariant(cells, p)
                discriminants = (s*s - 4*q for s, q in zip(pairs[::2], pairs[1::2]))
                self.assertEqual(cycle*cycle % p, prod(discriminants) % p, (label, entries))
