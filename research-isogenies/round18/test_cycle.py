"""Finite correctness, serialization and certificate tests. No strength estimates."""
import itertools
import json
import unittest
from hashlib import shake_256
from pathlib import Path
from unittest.mock import patch

from action import Field, certify
from cycle_kem import CycleKEM, invariant, project
from test_small_action import reference


def tiny():
    scheme = CycleKEM.__new__(CycleKEM)
    scheme._init(Field((3, 5, 7)), 0, 1)
    return scheme


class InvariantTests(unittest.TestCase):
    def test_exact_orbits(self):
        # Independent classification by enumerating every row and column flip.
        by_orbit, by_features = {}, {}
        switches = set()
        for a, b, x, y in itertools.product((0, 1), repeat=4):
            switches.add((a ^ x, a ^ y, b ^ x, b ^ y))
        self.assertEqual(len(switches), 8)
        alphabet = list(itertools.product(range(3), repeat=2))
        for cells in itertools.product(alphabet, repeat=4):
            orbit = min(tuple(cell[::-1] if flip else cell for cell, flip in zip(cells, pattern))
                        for pattern in switches)
            features = invariant(cells, 3)
            self.assertEqual(by_orbit.setdefault(orbit, features), features)
            self.assertEqual(by_features.setdefault(features, orbit), orbit)
            c, *pairs = features
            squared = 1
            for i in range(0, 8, 2):
                squared *= pairs[i]**2 - 4*pairs[i+1]
            self.assertEqual(c*c % 3, squared % 3)
        self.assertEqual((len(by_orbit), len(by_features)), (1377, 1377))

    def test_cycle_distinguishes_one_swap(self):
        a = [(1, 4), (9, 16), (25, 36), (49, 64)]
        b = [a[0][::-1], *a[1:]]
        f, g = (invariant(cells, 419) for cells in (a, b))
        self.assertEqual(f[1:], g[1:])
        self.assertNotEqual(f[0], g[0])
        for r in range(419):
            self.assertNotEqual(project(f, r, 419), project(g, r, 419))

    def test_lifts_and_sides(self):
        kem = tiny()
        a, b = ((1, 0, 0), (0, 1, 0)), ((0, 0, 1), (1, -1, 1))
        cells = []
        for v in a:
            for w in b:
                plus = tuple(x+y for x, y in zip(v, w))
                minus = tuple(x-y for x, y in zip(v, w))
                cells.append((reference(0, plus)**2 % 419, reference(0, minus)**2 % 419))
        self.assertEqual(kem._pair(a), (158, 199))
        self.assertEqual(kem._pair(b), (75, 144))
        self.assertEqual(cells, [(205, 225), (178, 28), (343, 28), (205, 36)])
        self.assertEqual(invariant(cells, 419), (202, 11, 35, 206, 375, 371, 386, 241, 257))
        self.assertEqual(project(invariant(cells, 419), 37, 419), 10)
        for r in (0, 1, 37, 255):
            target = sum(c * r**i for i, c in enumerate(invariant(cells, 419))) % 419
            for sender, secret, public in ((True, b, a), (False, a, b)):
                for s, t in itertools.product((-1, 1), repeat=2):
                    lifts = tuple(z * reference(0, v) % 419 for z, v in zip((s, t), public))
                    self.assertEqual(kem._evaluate(secret, lifts, r, sender=sender), target)


class KEMTests(unittest.TestCase):
    def setUp(self):
        self.kem = tiny()
        self.sk = bytes.fromhex("988988")
        self.pk = self.kem._public(self.sk)

    def test_roundtrip(self):
        for m in (0, 1, 2, 256, 418):
            ct, key = self.kem._encaps_with_message(self.pk, m)
            self.assertEqual(len(key), 32)
            self.assertEqual(self.kem.decaps(self.sk, ct), key)
            self.assertEqual(self.kem._encaps_with_message(self.pk, m), (ct, key))

    def test_degenerate_ephemeral_pairs(self):
        # FO coins cover the entire tape, including both identity and repeats.
        for raw in ("888888", "998888", "988888", "978888"):
            for r in (0, 255):
                def fixture(tag, pk, m, length):
                    if tag == b"G":
                        return bytes.fromhex(raw) + bytes([r])
                    return shake_256(tag + pk + m.to_bytes(2, "big")).digest(length)
                with patch.object(self.kem, "_hash", fixture):
                    ct, key = self.kem._encaps_with_message(self.pk, 23)
                    self.assertEqual(self.kem.decaps(self.sk, ct), key)

    def test_retry_and_random_api(self):
        with patch("cycle_kem.token_bytes", side_effect=[b"\x88"*3, b"\x99\x88\x88", self.sk]):
            self.assertEqual(self.kem.keygen(), (self.pk, self.sk))
        pk, sk = self.kem.keygen()
        ct, key = self.kem.encaps(pk)
        self.assertEqual(self.kem.decaps(sk, ct), key)

    def test_reference_reencryption(self):
        """Compare optimized rejection against independent full re-encryption."""
        kem = self.kem
        ct, _ = kem._encaps_with_message(self.pk, 102)
        mutations = [ct] + [ct[:i] + bytes([c ^ 1]) + ct[i+1:] for i, c in enumerate(ct)]
        for data in mutations:
            try:
                pair = kem._read_pair(data[:2], recipient=False)
            except ValueError:
                expected = None
            else:
                r, body = data[2], int.from_bytes(data[3:], "big")
                value = kem._evaluate(kem._vectors(self.sk), pair, r, sender=False)
                regenerated, key = kem._encaps_with_message(self.pk, (body - value) % kem.p)
                expected = key if regenerated == data else None
            self.assertEqual(kem.decaps(self.sk, data), expected)

    def test_decoding_and_rejection(self):
        kem = self.kem
        ct, _ = kem._encaps_with_message(self.pk, 42)
        for bad in (b"", ct[:-1], ct + b"\0", b"\xff\xff" + ct[2:],
                    ct[:3] + (419).to_bytes(2, "big"), kem._pack((2, 1)) + ct[2:],
                    ct[:2] + bytes([ct[2] ^ 1]) + ct[3:], ct[:-1] + bytes([ct[-1] ^ 1])):
            self.assertIsNone(kem.decaps(self.sk, bad))
        other = bytes.fromhex("898898")
        self.assertIsNone(kem.decaps(other, ct))
        for bad in (b"", self.pk+b"\0", b"\xff\xff", kem._pack((2, 3)),
                    kem._pack((0, 158)), kem._pack((158, 158))):
            with self.assertRaises(ValueError):
                kem.encaps(bad)
        with self.assertRaises(ValueError):
            kem.decaps(self.sk[1:], ct)
        with self.assertRaises(ValueError):
            kem._encaps_with_message(self.pk, 419)


class ProfileTests(unittest.TestCase):
    def test_parameters(self):
        expected = {128: (520, 130, 75, 259, 660), 192: (777, 194, 104, 388, 974),
                    256: (1030, 258, 131, 515, 1284)}
        for label, sizes in expected.items():
            k = CycleKEM(label)
            self.assertTrue(certify(k.field.primes, 6))
            self.assertEqual(k.p % 8, 3)
            self.assertLess(1 << (4*label), k.p)
            gamma = 8*k.r_bytes + 2*(k.sk_bytes - 1)
            self.assertEqual((k.p.bit_length(), k.pk_bytes, k.sk_bytes, k.ct_bytes, gamma), sizes)
            self.assertEqual(len(k._pack((k.radix-1, k.radix-1))), k.pk_bytes)
            with self.assertRaises(ValueError):
                k._pack((k.radix, 0))
        self.assertFalse(certify((3, 5, 5), 6))
        self.assertFalse(certify((3, 5, 7), 2))
        self.assertFalse(certify((3, 5, 13), 6))  # 779 = 19 * 41
        with self.assertRaises(ValueError):
            CycleKEM(0)

    def test_published_encodings(self):
        for label in (128, 192, 256):
            k = CycleKEM(label)
            vector = json.loads(Path(__file__).with_name(f"vector_{label}.json").read_text())
            pk, sk, ct, key = (bytes.fromhex(vector[name]) for name in ("pk", "sk", "ct", "key"))
            self.assertEqual((len(pk), len(sk), len(ct), len(key)),
                             (k.pk_bytes, k.sk_bytes, k.ct_bytes, 32))
            self.assertEqual(k._pack(k._read_pair(pk, recipient=True)), pk)
            ephemeral = ct[:k.pk_bytes]
            self.assertEqual(k._pack(k._read_pair(ephemeral, recipient=False)), ephemeral)
            self.assertLess(int.from_bytes(ct[-k.field.width:], "big"), k.p)
            m = int(vector["m"], 16)
            self.assertEqual(k._hash(b"H", pk, m, 32), key)
            coins = k._hash(b"G", pk, m, k.sk_bytes + k.r_bytes)
            self.assertEqual(coins[k.sk_bytes:], ct[k.pk_bytes:k.pk_bytes+k.r_bytes])


if __name__ == "__main__":
    unittest.main()
