"""Finite correctness and encoding checks for SG-DIFRA Chord."""
from collections import Counter
from hashlib import shake_256
from itertools import product
import json
from pathlib import Path
from unittest import TestCase
from unittest.mock import patch

from action import Field
from check_chord import folded_half
from check_primes import factors
from chord_kem import ChordKEM, chord, fold, read, width
from test_small_action import DEGREES, P, member, reference


def tiny():
    k = ChordKEM.__new__(ChordKEM)
    k._init(Field(DEGREES), 0, 8)
    return k


class ChordMathTests(TestCase):
    def test_exact_fibers(self):
        # Direct group orbits rather than inverse formulas for the transform.
        seen = {}
        sizes = Counter()
        for u, v in product(range(P), repeat=2):
            orbit = min((u, v), (v, u), (-u % P, -v % P), (-v % P, -u % P))
            pad = chord(u, v, P)
            self.assertEqual(pad, (folded_half(u+v, P), folded_half(u-v, P)))
            self.assertEqual(seen.setdefault(pad, orbit), orbit)
            sizes[pad] += 1
        self.assertEqual(len(set(seen.values())), 210**2)
        self.assertEqual(Counter(sizes.values()), {1: 1, 2: 418, 4: 43681})

    def test_linear_classification(self):
        # All invertible two-row maps over each of three small fields.
        for p in (3, 5, 7):
            rows = list(product(range(p), repeat=2))
            stable = {r for r in rows if all(
                fold(r[0]*u+r[1]*v, p) == fold(r[0]*v+r[1]*u, p)
                for u, v in rows)}
            actual = {(r, s) for r, s in product(stable, repeat=2)
                      if (r[0]*s[1]-r[1]*s[0]) % p}
            expected = set()
            for a, b in product(range(1, p), repeat=2):
                plus, minus = (a, a), (b, p-b)
                expected.update(((plus, minus), (minus, plus)))
            self.assertEqual(actual, expected)

    def test_both_roles(self):
        k = tiny()
        cases = 0
        for a, b in product(product(range(-1, 2), repeat=3), repeat=2):
            A, B = reference(0, a), reference(0, b)
            if A == 0:
                continue
            u = reference(0, tuple(x+y for x, y in zip(a, b)))
            v = reference(0, tuple(x-y for x, y in zip(a, b)))
            expected = folded_half(u+v, P), folded_half(u-v, P)
            for sign in (-1, 1):
                self.assertEqual(k._mask(b, sign*A % P, sender=True), expected)
                self.assertEqual(k._mask(a, sign*B % P, sender=False), expected)
            cases += 1
        self.assertEqual(cases, 702)

    def test_role_order(self):
        k = tiny()
        a, b = (1, 0, 0), (1, -1, 1)
        self.assertEqual(k._mask(b, 158, sender=True), (58, 133))
        self.assertEqual(k._mask(a, 144, sender=False), (58, 133))
        self.assertEqual(k._mask(a, 144, sender=True), (133, 58))
        self.assertEqual(k._mask((0, 0, 0), 158, sender=True), (158, 0))

    def test_translation(self):
        k = tiny()
        for mask in ((0, 0), (58, 133), (209, 209)):
            outputs = set()
            for m in range(k.messages):
                x, y = divmod(m, 210)
                body = k._translate(m, mask, 1)
                self.assertEqual(divmod(body, 210), ((x+mask[0]) % 210, (y+mask[1]) % 210))
                self.assertEqual(k._translate(body, mask, -1), m)
                outputs.add(body)
            self.assertEqual(len(outputs), k.messages)


class ChordKEMTests(TestCase):
    def setUp(self):
        self.k = tiny()
        self.pk = bytes.fromhex("9e")
        self.sk = bytes.fromhex("0988")

    def test_generated_and_boundary_messages(self):
        k = self.k
        with patch("chord_kem.randbelow", side_effect=[0x888, 0x988]) as draw:
            self.assertEqual(k.keygen(), (self.pk, self.sk))
            self.assertEqual(draw.call_count, 2)
        for m in (0, 1, 209, 210, 44098, 44099):
            with patch("chord_kem.randbelow", return_value=m) as draw:
                ct, key = k.encaps(self.pk)
                draw.assert_called_once_with(44100)
            self.assertEqual(k.decaps(self.sk, ct), key)
            # The opposite representative gives the same ordered pad.
            self.assertEqual(k.decaps(bytes.fromhex("0788"), ct), key)
            if m == 44098:
                self.assertEqual(ct.hex(), "0928b6f2")
                self.assertEqual(key.hex(),
                                 "e290796c13d64d9251c94e5de19732fe515f8fd51a3704e3473dc746429c40ea")

    def test_identity_sender_and_salt_binding(self):
        k = self.k
        with patch.object(k, "_coins", return_value=((0, 0, 0), 255)):
            ct, key = k._encaps_with_message(self.pk, 0)
            self.assertEqual(ct, k._encode(255, 0, 158*210))
            self.assertEqual(k.decaps(self.sk, ct), key)
            for salt in (0, 1, 254):
                self.assertIsNone(k.decaps(self.sk, k._encode(salt, 0, 158*210)))
            # With fixed coins every message has the same header.
            other = k._encode(255, 0, 158*210+1)
            self.assertEqual(k.decaps(self.sk, other), k._encaps_with_message(self.pk, 1)[1])

    def test_canonical_inputs(self):
        k = self.k
        self.assertFalse(member(2))
        for pk in (b"", b"\x00", b"\x02", b"\xd2", b"\0"+self.pk):
            with self.assertRaises(ValueError):
                k.encaps(pk)
        for ct in (b"", bytes(3), bytes(5), k.ciphertexts.to_bytes(4, "big"),
                   bytes.fromhex("ffffffff"), k._encode(1, 2, 0), bytearray(4)):
            self.assertIsNone(k.decaps(self.sk, ct))
        for sk in (self.sk[1:], b"\x19\x88", b"\x08\x88"):
            with self.assertRaises(ValueError):
                k.decaps(sk, bytes(4))
        for label in (0, 127, 128.0, True):
            with self.assertRaises(ValueError):
                ChordKEM(label)

    def test_coin_and_packing_boundaries(self):
        for label in (128, 192, 256):
            k = ChordKEM(label)
            bits = 4*k.n + k.salts.bit_length()-1
            byte_count = (bits+7)//8
            for tape in (0, 1, k.tapes//2, k.tapes-1):
                expected = tuple(int(d, 16)-8 for d in f"{tape:0{k.n}x}")
                for salt in (0, 1, k.salts-1):
                    payload = tape*k.salts + salt
                    for padding in (0, 2**(8*byte_count-bits)-1):
                        raw = ((padding << bits)+payload).to_bytes(byte_count, "big")
                        with patch("chord_kem.shake_256") as xof:
                            xof.return_value.digest.return_value = raw
                            self.assertEqual(k._coins(b"pk", b"msg"), (expected, salt))
                            xof.return_value.digest.assert_called_once_with(byte_count)
            for r, v, x, y in product((0, k.salts-1), *((0, k.B-1),)*3):
                encoded = k._encode(r, v, x*k.B+y)
                self.assertEqual(read(encoded, k.ciphertexts), r*k.B**3+v*k.B**2+x*k.B+y)

    def test_full_profiles(self):
        expected = {128: (65, 38, 250, 438), 192: (97, 52, 374, 665), 256: (129, 66, 498, 894)}
        for t, (pw, sw, cw, s) in expected.items():
            k = ChordKEM(t)
            self.assertEqual(k.field.primes, factors(t))
            self.assertEqual((k.pk_bytes, k.sk_bytes, k.ct_bytes), (pw, sw, cw))
            self.assertEqual(k.salts, 2**s)
            self.assertEqual(s+k.n-1, 4*t)
            for limit in (k.tapes, k.B, k.messages, k.ciphertexts):
                w = width(limit)
                self.assertLess(256**(w-1), limit)
                self.assertLessEqual(limit, 256**w)
                self.assertEqual(read((limit-1).to_bytes(w, "big"), limit), limit-1)
                with self.assertRaises(ValueError):
                    read(bytes(w+1), limit)
                if limit < 256**w:
                    with self.assertRaises(ValueError):
                        read(limit.to_bytes(w, "big"), limit)
            saved = json.loads(Path(__file__).with_name(f"chord_{t}.json").read_bytes())
            pk, sk, m, ct, key = (bytes.fromhex(saved[x]) for x in ("pk", "sk", "m", "ct", "key"))
            self.assertEqual(tuple(map(len, (pk, sk, ct, key))), (pw, sw, cw, 32))
            self.assertNotEqual(read(pk, k.B), 0)
            self.assertTrue(k.field.valid(read(pk, k.B)))
            self.assertEqual(len(k._vector(read(sk, k.tapes))), k.n)
            self.assertEqual(read(m, k.messages), int.from_bytes(m, "big"))
            salt, tail = divmod(read(ct, k.ciphertexts), k.B**3)
            v, body = divmod(tail, k.B**2)
            self.assertTrue(k.field.valid(v))
            self.assertEqual(k._encode(salt, v, body), ct)
            self.assertEqual(k._coins(pk, m)[1], salt)
            domain = b"SG-DIFRA/R18/Chord/v1\0" + t.to_bytes(2, "big")
            self.assertEqual(shake_256(domain+b"H"+pk+m).digest(32), key)
