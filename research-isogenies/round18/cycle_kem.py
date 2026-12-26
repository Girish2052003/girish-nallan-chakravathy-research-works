"""Round 18 research KEM. Variable-time. Do not use for real secrets."""
from hashlib import shake_256
from hmac import compare_digest
from secrets import randbelow, token_bytes

from action import Field, _prime


# Label -> (last prime in initial run starting at 3, final prime)
PROFILES = {128: (379, 701), 192: (569, 607), 256: (739, 911)}


def invariant(edges, p):
    """Four ordered (u,v) cells, with unordered roots per cell and a cycle sign."""
    if len(edges) != 4:
        raise ValueError("the rectangle has four cells")
    cycle = 1
    coeffs = []
    for u, v in edges:
        cycle = cycle * (u - v) % p
        coeffs.extend(((u + v) % p, u * v % p))
    return (cycle, *coeffs)


def project(coeffs, r, p):
    """Evaluate the ascending coefficient list at the public challenge."""
    value = 0
    for coefficient in reversed(coeffs):
        value = (value*r + coefficient) % p
    return value


class CycleKEM:
    """One external profile per instance. Encapsulation returns (ct, key)."""
    def __init__(self, label):
        if type(label) is not int or label not in PROFILES:
            raise ValueError("unknown research profile")
        high, last = PROFILES[label]
        primes = tuple(n for n in range(3, high + 1, 2) if _prime(n)) + (last,)
        self._init(Field(primes), label, label // 2)

    def _init(self, field, label, challenge_bytes):
        self.field = field
        self.p = field.p
        self.label = label
        self.radix = (self.p + 1) // 2
        self.pk_bytes = ((self.radix**2 - 1).bit_length() + 7) // 8
        self.sk_bytes = len(field.primes)
        self.r_bytes = challenge_bytes
        if 1 << (8 * challenge_bytes) > self.p:
            raise ValueError("challenge outside the field")
        self.ct_bytes = self.pk_bytes + self.r_bytes + field.width
        self.domain = b"SG-DIFRA/R18/Cycle/v1\0" + label.to_bytes(2, "big")

    def _vectors(self, tape):
        if type(tape) is not bytes or len(tape) != self.sk_bytes:
            raise ValueError("invalid action tape")
        return tuple((b >> 4) - 8 for b in tape), tuple((b & 15) - 8 for b in tape)

    def _pair(self, vectors):
        first, second = (self.field.act(0, v) for v in vectors)
        return min(first, self.p-first), min(second, self.p-second)

    def _pack(self, pair):
        a, b = pair
        if not (0 <= a < self.radix and 0 <= b < self.radix):
            raise ValueError("noncanonical lift")
        return (a*self.radix + b).to_bytes(self.pk_bytes, "big")

    def _read_pair(self, data, *, recipient):
        if type(data) is not bytes or len(data) != self.pk_bytes:
            raise ValueError("invalid pair length")
        a, b = divmod(int.from_bytes(data, "big"), self.radix)
        if a >= self.radix or (recipient and (a == 0 or b == 0 or a == b)):
            raise ValueError("invalid pair")
        if not (self.field.valid(a) and self.field.valid(b)):
            raise ValueError("invalid action coefficient")
        return a, b

    def _evaluate(self, secret, public, r, *, sender):
        # Rows are always the recipient's. Columns are always the sender's.
        edges = []
        for i, j in ((0, 0), (0, 1), (1, 0), (1, 1)):
            a, v = (public[i], secret[j]) if sender else (public[j], secret[i])
            u = self.field.act(a, v)
            w = self.field.act((-a) % self.p, v)
            edges.append((u*u % self.p, w*w % self.p))
        return project(invariant(edges, self.p), r, self.p)

    def _hash(self, tag, pk, m, length):
        encoded = m.to_bytes(self.field.width, "big")
        return shake_256(self.domain + tag + pk + encoded).digest(length)

    def _header(self, pk, m):
        tape = self._hash(b"G", pk, m, self.sk_bytes + self.r_bytes)
        vectors = self._vectors(tape[:self.sk_bytes])
        r_bytes = tape[self.sk_bytes:]
        return self._pack(self._pair(vectors)) + r_bytes, vectors

    def _public(self, sk):
        pair = self._pair(self._vectors(sk))
        if 0 in pair or pair[0] == pair[1]:
            raise ValueError("inadmissible recipient")
        return self._pack(pair)

    def keygen(self):
        while True:
            sk = token_bytes(self.sk_bytes)
            pair = self._pair(self._vectors(sk))
            if 0 not in pair and pair[0] != pair[1]:
                return self._pack(pair), sk

    def _encaps_with_message(self, pk, m):
        """Deterministic entry for published test vectors only."""
        if type(m) is not int or not 0 <= m < self.p:
            raise ValueError("invalid message")
        public = self._read_pair(pk, recipient=True)
        header, secret = self._header(pk, m)
        r = int.from_bytes(header[self.pk_bytes:], "big")
        value = self._evaluate(secret, public, r, sender=True)
        body = ((m + value) % self.p).to_bytes(self.field.width, "big")
        return header + body, self._hash(b"H", pk, m, 32)

    def encaps(self, pk):
        return self._encaps_with_message(pk, randbelow(self.p))

    def decaps(self, sk, ct):
        """Return the shared key or None. Invalid private keys raise ValueError."""
        secret = self._vectors(sk)
        if type(ct) is not bytes or len(ct) != self.ct_bytes:
            return None
        cut = self.pk_bytes + self.r_bytes
        body = int.from_bytes(ct[cut:], "big")
        if body >= self.p:
            return None
        try:
            ephemeral = self._read_pair(ct[:self.pk_bytes], recipient=False)
        except ValueError:
            return None
        pk = self._public(sk)
        r = int.from_bytes(ct[self.pk_bytes:cut], "big")
        value = self._evaluate(secret, ephemeral, r, sender=False)
        m = (body - value) % self.p
        header, _ = self._header(pk, m)
        # When headers match, the sign-orbit identity gives the same mask.
        # This checks the entire ciphertext without repeating eight actions.
        expected = header + ((m + value) % self.p).to_bytes(self.field.width, "big")
        if not compare_digest(ct, expected):
            return None
        return self._hash(b"H", pk, m, 32)
