"""All Chord messages for the worked recipient, with both private signs."""
from collections import Counter
from functools import cache
from hashlib import sha256, shake_256
from struct import pack
from unittest import TestCase
from unittest.mock import patch

from action import Field
from chord_kem import ChordKEM
from test_small_action import DEGREES, P, reference


PK = bytes.fromhex("9e")
TAPES = (bytes.fromhex("0988"), bytes.fromhex("0788"))
DOMAIN = b"SG-DIFRA/R18/Chord/v1\0\0\0"
B = 210


def half_label(value):
    """Choose the even sign, then divide as an ordinary integer."""
    z = value % P
    return (P-z if z % 2 else z) // 2


def affine_example(message):
    """Derive the public example using oriented sums and affine Vélu steps."""
    suffix = PK + pack(">H", message)
    first, second, salt = shake_256(DOMAIN + b"G" + suffix).digest(3)
    key = shake_256(DOMAIN + b"H" + suffix).digest(32)
    # Drop the unused high nibble. The recipient vector is (1, 0, 0).
    i, j, k = first % 16 - 8, second // 16 - 8, second % 16 - 8
    sender = reference(0, (i, j, k))
    u = reference(0, (1+i, j, k))
    v = reference(0, (1-i, -j, -k))
    x = message // B + half_label(u+v)
    y = message % B + half_label(u-v)
    code = salt*B**3 + min(sender, P-sender)*B**2 + (x % B)*B + y % B
    return pack(">I", code), key, sender == 0, (x >= B, y >= B)


class ChordAgreementTests(TestCase):
    def test_all_messages_both_signs(self):
        field = Field(DEGREES)
        # Reuse only identical field calls in this finite test. The first
        # evaluation still runs the projective implementation with real draws.
        field.act = cache(field.act)
        field.valid = cache(field.valid)
        kem = ChordKEM.__new__(ChordKEM)
        kem._init(field, 0, 8)
        self.assertEqual((kem.p, kem.B, kem.messages), (419, 210, 44100))
        for sk in TAPES:
            with patch("chord_kem.randbelow", side_effect=[int.from_bytes(sk, "big")]) as draw:
                self.assertEqual(kem.keygen(), (PK, sk))
                draw.assert_called_once_with(4096)

        # Check the recovered bytes themselves at both hash calls. Forward
        # every input unchanged to the real SHAKE256 implementation.
        calls = []

        def observed_hash(data):
            calls.append(data)
            return shake_256(data)

        samples = iter(range(B**2))

        def next_message(limit):
            self.assertEqual(limit, B**2)
            return next(samples)

        digest = sha256()
        seen = set()
        wraps = Counter()
        identities = 0
        with patch("chord_kem.randbelow", next_message), patch("chord_kem.shake_256", observed_hash):
            for m in range(B**2):
                ct, key, identity, wrap = affine_example(m)
                message = pack(">H", m)
                expected = [DOMAIN + tag + PK + message for tag in (b"G", b"H")]
                calls.clear()
                self.assertEqual(kem.encaps(PK), (ct, key), m)
                self.assertEqual(calls, expected, m)
                for sk in TAPES:
                    calls.clear()
                    self.assertEqual(kem.decaps(sk, ct), key, (m, sk))
                    self.assertEqual(calls, expected, (m, sk))
                seen.add(ct)
                wraps[wrap] += 1
                identities += identity
                digest.update(message + ct + key)

        self.assertIsNone(next(samples, None))
        self.assertEqual(len(seen), B**2)
        self.assertEqual(identities, 1657)
        self.assertEqual(wraps, {(False, False): 13328, (True, False): 7949,
                                 (False, True): 11324, (True, True): 11499})
        self.assertEqual(digest.hexdigest(),
                         "13c0ac3669fa60d47fd00e1947b75b7dd2ac6b033bdc9dd5927c48cc592eb1ee")
