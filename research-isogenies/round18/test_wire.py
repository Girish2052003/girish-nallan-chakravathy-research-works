"""Round 18 byte formats. All examples are public test data."""
from hashlib import sha256
from itertools import product
import json
from pathlib import Path
from unittest import TestCase

from action import Field
from cycle_kem import CycleKEM
from test_small_action import DEGREES, P, member


def transcript_digest(label):
    """Fingerprint decoded components, including ordered signed exponents."""
    kem = CycleKEM(label)
    vector = json.loads(Path(__file__).with_name(f"vector_{label}.json").read_bytes())
    sk, pk, ct, key = (bytes.fromhex(vector[k]) for k in ("sk", "pk", "ct", "key"))
    m = int(vector["m"], 16)
    n, b, h, w = kem.sk_bytes, kem.pk_bytes, kem.r_bytes, kem.field.width
    if vector["label"] != label or tuple(map(len, (sk, pk, ct, key))) != (n, b, b+h+w, 32):
        raise ValueError("unexpected label or size")
    recipient = kem._read_pair(pk, recipient=True)
    ephemeral = kem._read_pair(ct[:b], recipient=False)
    coins = kem._hash(b"G", pk, m, n+h)
    if coins[n:] != ct[b:b+h] or kem._hash(b"H", pk, m, 32) != key:
        raise ValueError("fixture transcript mismatch")
    digest = sha256(label.to_bytes(2, "big"))
    for value in (kem.p, *recipient, *ephemeral):
        digest.update(value.to_bytes(w, "big"))
    for tape in (sk, coins[:n]):
        for vector_part in kem._vectors(tape):
            digest.update(bytes(e % 256 for e in vector_part))
    digest.update(ct[b:])
    digest.update(m.to_bytes(w, "big"))
    digest.update(key)
    return digest.hexdigest()


class WireTests(TestCase):
    def test_decoded_transcripts(self):
        pinned = json.loads(Path(__file__).with_name("wire_digests.json").read_bytes())
        self.assertEqual(pinned, {str(t): transcript_digest(t) for t in (128, 192, 256)})

    def test_all_two_byte_pairs(self):
        # Direct point counts specify the valid set independently of Field.valid.
        kem = CycleKEM.__new__(CycleKEM)
        kem._init(Field(DEGREES), 0, 1)
        self.assertEqual((kem.p, kem.pk_bytes), (P, 2))
        lifts = [a for a in range((P+1)//2) if member(a)]
        self.assertEqual(len(lifts), 14)
        # Enumerate in specification order with a running counter. No call to
        # the reference packer or divmod is used to form expected encodings.
        expected = {}
        for index, pair in enumerate(product(range((P+1)//2), repeat=2)):
            if pair[0] in lifts and pair[1] in lifts:
                expected[index] = pair
        for recipient in (False, True):
            accepted = 0
            for index in range(65536):
                raw = index.to_bytes(2, "big")
                want = expected.get(index)
                if recipient and want and (0 in want or want[0] == want[1]):
                    want = None
                try:
                    pair = kem._read_pair(raw, recipient=recipient)
                except ValueError:
                    self.assertIsNone(want, (index, recipient))
                else:
                    self.assertEqual(pair, want, (index, recipient))
                    self.assertEqual(kem._pack(pair), raw)
                    accepted += 1
            self.assertEqual(accepted, 156 if recipient else 196)

    def test_all_nibbles(self):
        # Rotate the byte sequence so each position sees every possible byte.
        for label in (128, 192, 256):
            kem = CycleKEM(label)
            for start in range(256):
                tape = bytes((start+i) % 256 for i in range(kem.sk_bytes))
                high, low = kem._vectors(tape)
                self.assertEqual(len(high), len(tape))
                self.assertEqual(len(low), len(tape))
                self.assertTrue(all(-8 <= v <= 7 for v in high+low))
                self.assertEqual(bytes(16*(a+8)+b+8 for a, b in zip(high, low)), tape)

    def test_full_size_boundaries(self):
        for label in (128, 192, 256):
            kem = CycleKEM(label)
            b, w = kem.pk_bytes, kem.field.width
            radix = (kem.p+1)//2
            # Range and byte ordering can be checked without assuming that
            # arbitrary in-range integers represent valid curve coefficients.
            for x, y in product((0, 1, radix-1), repeat=2):
                self.assertEqual(kem._pack((x, y)), (x*radix+y).to_bytes(b, "big"))
            for code in (radix**2, 256**b-1):
                for recipient in (False, True):
                    with self.assertRaises(ValueError):
                        kem._read_pair(code.to_bytes(b, "big"), recipient=recipient)
            v = json.loads(Path(__file__).with_name(f"vector_{label}.json").read_bytes())
            sk, ct = bytes.fromhex(v["sk"]), bytes.fromhex(v["ct"])
            for code in (kem.p, 256**w-1):
                self.assertIsNone(kem.decaps(sk, ct[:-w]+code.to_bytes(w, "big")))
            for length in range(len(ct)):
                self.assertIsNone(kem.decaps(sk, ct[:length]))
            self.assertIsNone(kem.decaps(sk, ct+bytes(1)))
