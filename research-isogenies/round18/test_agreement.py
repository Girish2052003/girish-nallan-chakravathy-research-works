"""Honest agreement for every message of the worked recipient at p = 419."""
from hashlib import sha256, shake_256
from struct import pack
from unittest import TestCase
from unittest.mock import patch

from action import Field
from cycle_kem import CycleKEM
from test_small_action import DEGREES, P, reference


# Public test data from the worked example. Negating either recipient vector
# leaves the ordered sign classes unchanged. Label 0 is local to this test.
ROWS = ((1, 0, 0), (0, 1, 0))
TAPES = tuple(bytes.fromhex(s) for s in ("988988", "788988", "988788", "788788"))
PK = pack(">H", 210 * 158 + 199)
DOMAIN = b"SG-DIFRA/R18/Cycle/v1\x00\x00\x00"


def affine_exchange(m):
    """Use known vectors, affine Vélu sums and direct powers throughout."""
    suffix = PK + pack(">H", m)
    coins = shake_256(DOMAIN + b"G" + suffix).digest(4)
    key = shake_256(DOMAIN + b"H" + suffix).digest(32)
    r = coins[3]
    columns = tuple(tuple(divmod(z, 16)[j] - 8 for z in coins[:3]) for j in (0, 1))
    raw = [reference(0, b) for b in columns]
    x, y = (min(a, P-a) for a in raw)
    cycle, terms = 1, 0
    for i, row in enumerate(ROWS):
        for j, column in enumerate(columns):
            plus = tuple(a+b for a, b in zip(row, column))
            minus = tuple(a-b for a, b in zip(row, column))
            u = reference(0, plus)**2 % P
            v = reference(0, minus)**2 % P
            cycle *= u-v
            degree = 4*i + 2*j + 1
            terms += (u+v)*r**degree + u*v*r**(degree+1)
    mask = (cycle + terms) % P
    ct = pack(">HBH", 210*x+y, r, (m+mask) % P)
    return ct, key, (x, y), mask


class AgreementTests(TestCase):
    def test_every_message_and_recipient_sign(self):
        kem = CycleKEM.__new__(CycleKEM)
        kem._init(Field(DEGREES), 0, 1)
        self.assertEqual((kem.p, kem.pk_bytes, kem.ct_bytes), (419, 2, 5))
        self.assertEqual(tuple(reference(0, a) for a in ROWS), (158, 199))
        # Supply only keygen and message draws. Field.act still chooses
        # random points, and the KEM derives the sender tape by SHAKE256.
        for sk in TAPES:
            with patch("cycle_kem.token_bytes", side_effect=[sk]) as draw:
                self.assertEqual(kem.keygen(), (PK, sk))
                draw.assert_called_once_with(3)

        digest = sha256()
        wraps = zeros = repeats = 0
        with patch("cycle_kem.randbelow", side_effect=range(P)) as sample:
            for m in range(P):
                with self.subTest(message=m):
                    ct, key, (x, y), mask = affine_exchange(m)
                    self.assertEqual(kem.encaps(PK), (ct, key))
                    for sk in TAPES:
                        self.assertEqual(kem.decaps(sk, ct), key, sk.hex())
                    digest.update(pack(">H", m) + ct + key)
                    wraps += m + mask >= P
                    zeros += 0 in (x, y)
                    repeats += x == y
            self.assertEqual(sample.call_count, P)
            for draw in sample.call_args_list:
                self.assertEqual(draw.args, (P,))
        self.assertEqual((wraps, zeros, repeats), (204, 28, 36))
        self.assertEqual(digest.hexdigest(),
                         "5f40f478338ba2eed0ac0dfd33679a711ea8d17e8e917c5eaec06227c867a390")

    def test_fixed_oracle_outputs(self):
        """Check the recovered message even when all shared keys are equal."""
        kem = CycleKEM.__new__(CycleKEM)
        kem._init(Field(DEGREES), 0, 1)
        # The worked sender has columns (0,0,1), (1,-1,1) and r=37.
        # Its fixed header represents (75,144), and its field mask is 10.
        coins = bytes.fromhex("89879925")
        header = pack(">HB", 210*75 + 144, 37)
        key = bytes(32)
        calls = []

        def constant_oracle(tag, pk, m, length):
            calls.append((tag, pk, m, length))
            return {b"G": coins, b"H": key}[tag]

        bodies = set()
        with patch.object(kem, "_hash", constant_oracle):
            for m in range(P):
                with self.subTest(message=m):
                    expected = [(b"G", PK, m, 4), (b"H", PK, m, 32)]
                    calls.clear()
                    ct, shared = kem._encaps_with_message(PK, m)
                    self.assertEqual(calls, expected)
                    self.assertEqual((ct, shared), (header + pack(">H", (m+10) % P), key))
                    bodies.add(ct[len(header):])
                    calls.clear()
                    self.assertEqual(kem.decaps(TAPES[0], ct), key)
                    self.assertEqual(calls, expected)
        self.assertEqual(len(bodies), P)
