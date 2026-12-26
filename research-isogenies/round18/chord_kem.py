"""SG-DIFRA Chord v1. Variable-time research code, for experiments only."""
from hashlib import shake_256
from hmac import compare_digest
from secrets import randbelow

from action import Field, _prime


# Use the same certified fields as Cycle, with a separate KEM and hash domain.
PROFILES = {128: (379, 701), 192: (569, 607), 256: (739, 911)}


def width(limit):
    """Minimum whole bytes for all integers in [0, limit)."""
    return ((limit - 1).bit_length() + 7) // 8


def read(data, limit):
    if type(data) is not bytes or len(data) != width(limit):
        raise ValueError("wrong encoding type or length")
    z = int.from_bytes(data, "big")
    if z >= limit:
        raise ValueError("noncanonical integer")
    return z


def fold(z, p):
    z %= p
    return min(z, p - z)


def chord(u, v, p):
    """Ordered midpoint and half-difference. Halve in F_p before folding."""
    half = (p + 1) // 2
    return fold((u + v) * half, p), fold((u - v) * half, p)


class ChordKEM:
    def __init__(self, label):
        if type(label) is not int or label not in PROFILES:
            raise ValueError("unknown Chord profile")
        end, last = PROFILES[label]
        primes = tuple(i for i in range(3, end + 1, 2) if _prime(i)) + (last,)
        self._init(Field(primes), label, 4 * label + 1 - len(primes))

    def _init(self, field, label, salt_bits):
        self.field = field
        self.label = label
        self.domain = b"SG-DIFRA/R18/Chord/v1\0" + label.to_bytes(2, "big")
        self.p = field.p
        self.B = (self.p + 1) // 2
        self.n = len(field.primes)
        self.tapes = 16**self.n
        self.salts = 1 << salt_bits
        self.messages = self.B**2
        self.ciphertexts = self.salts * self.B**3
        self.pk_bytes = width(self.B)
        self.sk_bytes = width(self.tapes)
        self.ct_bytes = width(self.ciphertexts)
        self.message_bytes = width(self.messages)

    def _vector(self, tape):
        return tuple(((tape >> (4*i)) & 15) - 8 for i in reversed(range(self.n)))

    def _point(self, vector):
        return fold(self.field.act(0, vector), self.p)

    def _public(self, vector):
        u = self._point(vector)
        if u == 0:
            raise ValueError("identity recipient")
        return u.to_bytes(self.pk_bytes, "big")

    def keygen(self):
        while True:
            tape = randbelow(self.tapes)
            u = self._point(self._vector(tape))
            if u:
                return u.to_bytes(self.pk_bytes, "big"), tape.to_bytes(self.sk_bytes, "big")

    def _coins(self, pk, message):
        limit = self.tapes * self.salts
        raw = shake_256(self.domain + b"G" + pk + message).digest(width(limit))
        # The limit is a power of two, so this drops unused high bits exactly.
        tape, salt = divmod(int.from_bytes(raw, "big") % limit, self.salts)
        return self._vector(tape), salt

    def _key(self, pk, message):
        return shake_256(self.domain + b"H" + pk + message).digest(32)

    def _mask(self, vector, peer, *, sender):
        first = self.field.act(peer, vector)
        second = self.field.act(-peer % self.p, vector)
        # Acting by b on -A(a) gives A(b-a), opposite to A(a-b).
        return chord(first, -second if sender else second, self.p)

    def _translate(self, number, mask, direction):
        x, y = divmod(number, self.B)
        return ((x + direction*mask[0]) % self.B * self.B
                + (y + direction*mask[1]) % self.B)

    def _encode(self, salt, v, body):
        return ((salt*self.B + v)*self.messages + body).to_bytes(self.ct_bytes, "big")

    def _encaps_with_message(self, pk, m):
        """Deterministic entry for public examples only."""
        u = read(pk, self.B)
        if u == 0 or not self.field.valid(u):
            raise ValueError("invalid recipient")
        if type(m) is not int or not 0 <= m < self.messages:
            raise ValueError("invalid message")
        message = m.to_bytes(self.message_bytes, "big")
        vector, salt = self._coins(pk, message)
        v = self._point(vector)
        mask = self._mask(vector, u, sender=True)
        body = self._translate(m, mask, 1)
        return self._encode(salt, v, body), self._key(pk, message)

    def encaps(self, pk):
        return self._encaps_with_message(pk, randbelow(self.messages))

    def decaps(self, sk, ct):
        """Return bytes or None on ciphertext rejection. Supply a generated sk."""
        vector = self._vector(read(sk, self.tapes))
        try:
            code = read(ct, self.ciphertexts)
        except ValueError:
            return None
        header, body = divmod(code, self.messages)
        _, v = divmod(header, self.B)
        if not self.field.valid(v):
            return None
        pk = self._public(vector)
        mask = self._mask(vector, v, sender=False)
        m = self._translate(body, mask, -1)
        message = m.to_bytes(self.message_bytes, "big")
        expected_vector, salt = self._coins(pk, message)
        # Re-encrypt from scratch, including both sender actions and the body.
        u = int.from_bytes(pk, "big")
        expected_v = self._point(expected_vector)
        expected_mask = self._mask(expected_vector, u, sender=True)
        expected = self._encode(salt, expected_v, self._translate(m, expected_mask, 1))
        if not compare_digest(ct, expected):
            return None
        return self._key(pk, message)
