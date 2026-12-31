"""Public SHAKE256, encoding, translation and sampler comparisons.

From c90/, run python3 -IBS tests/check_codec.py. Optional argument is the
C90 source directory. Requires a Unix shared-library toolchain and Python 3.10+.
"""
import ctypes as C
from hashlib import shake_256
from math import isqrt, prod
import os
from pathlib import Path
from random import Random
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else HERE.parent
U, N, P = C.c_uint, C.c_size_t, C.c_void_p
buf = C.create_string_buffer


def be(x, n):
    return x.to_bytes(n, 'big')


def integer(raw):
    return int.from_bytes(bytes(raw), 'big')


def width(limit):
    return ((limit - 1).bit_length() + 7) // 8


def bind(lib):
    signatures = {
        'configure': (C.c_int, U, N, N, N, N, U, U),
        'packbytes': (None, P, P, P, P),
        'splitbytes': (None, P, P, P, P),
        'parsebytes': (C.c_int, P),
        'transforms': (None, P, P, P, P, P),
        'folding': (None, P, P),
        'framed': (None, P, P, P, P, P),
        'samplebytes': (C.c_int, P, U, C.POINTER(U), P),
        'ch_shake': (None, P, N, P, N),
    }
    for name, (result, *args) in signatures.items():
        fn = getattr(lib, name)
        fn.restype = result
        fn.argtypes = args


def test_shake(lib):
    lengths = [0, 1, 7, 8, 31, 32, 135, 136, 137, 271, 272, 273, 407, 408, 409, 1024]
    for n in lengths:
        data = bytes((7 + 37*i) % 256 for i in range(n))
        for m in lengths:
            output = buf(m + 1)
            output[m] = 123
            lib.ch_shake(output, m, data, n)
            assert bytes(output) == shake_256(data).digest(m) + b'\x7b'
    print(f'SHAKE256: {len(lengths)**2} input/output length pairs matched hashlib')


def test_profile(lib, profile, top, last):
    primes = [i for i in range(3, top+1, 2)
              if all(i % j for j in range(2, isqrt(i)+1))] + [last]
    B = 2 * prod(primes)
    p = 2*B - 1
    n = len(primes)
    salt = 4*profile + 1 - n if profile else 8
    limit = (1 << salt)*B**3
    k, m, ct = width(B), width(B*B), width(limit)
    glen = (4*n + salt + 7)//8
    assert lib.configure(profile, k, width(16**n), ct, m, n, salt)
    rng = Random(31 + profile)
    edge = (0, 1, B-2, B-1)
    triples = [(v, x, y) for v in edge for x in edge for y in edge]
    triples += [tuple(rng.randrange(B) for _ in range(3)) for _ in range(64)]
    for i, (v, x, y) in enumerate(triples):
        s = (0, 2**salt-1, rng.randrange(2**salt))[i % 3]
        expected = ((s*B + v)*B + x)*B + y
        code = buf(ct)
        lib.packbytes(code, be(s, (salt+7)//8), be(v, k), be(x, k)+be(y, k))
        assert bytes(code) == be(expected, ct)
        plus, minus, back = buf(k), buf(k), buf(k)
        lib.transforms(be(x, k), be(y, k), plus, minus, back)
        assert [integer(t) for t in (plus, minus, back)] == [(x+y) % B, (x-y) % B, x]
        pk, msg = be(v, k), be(x*B+y, m)
        g, h, e = buf(glen), buf(32), (C.c_byte * n)()
        lib.framed(pk, msg, g, h, e)
        prefix = b'SG-DIFRA/R18/Chord/v1\0' + be(profile, 2)
        assert bytes(g) == shake_256(prefix + b'G' + pk + msg).digest(glen)
        assert bytes(h) == shake_256(prefix + b'H' + pk + msg).digest(32)
        tape = integer(g) >> salt
        assert list(e) == [((tape >> (4*j)) & 15)-8 for j in reversed(range(n))]

    numbers = [0, 1, B-1, B, B**2-1, B**2, B**3-1, B**3,
               limit-1, limit, limit+1, 2**(8*ct)-1]
    numbers += [rng.getrandbits(8*ct) for _ in range(128)]
    for code in numbers:
        remainder, digits, message = buf(ct), buf(3*k), buf(m)
        lib.splitbytes(be(code, ct), remainder, digits, message)
        q, y = divmod(code, B)
        q, x = divmod(q, B)
        q, v = divmod(q, B)
        assert integer(remainder) == q
        assert bytes(digits) == be(v, k) + be(x, k) + be(y, k)
        assert integer(message) == x*B + y
    # The coefficient v=0 is admissible in ciphertexts, v=2 is singular.
    # These are parser outcomes only, prior to re-encryption.
    assert lib.parsebytes(be(0, ct)) == 1
    assert lib.parsebytes(be(limit - B**3 + B**2 - 1, ct)) == 1
    assert lib.parsebytes(be(2*B**2, ct)) == 0
    assert lib.parsebytes(be(limit, ct)) == 0
    assert lib.parsebytes(bytes([255])*ct) == 0

    folds = ([0, 1, 2, B-1, B, p-2, p-1] + [rng.randrange(p) for _ in range(128)]
             if profile else list(range(p)))
    for a in folds:
        digit = buf(k)
        lib.folding(be(a, width(p)), digit)
        assert integer(digit) == min(a, p-a)

    # Rejection sampling for a pool of 256 draws, with public scripted bytes.
    invalid, good = be(B**2, m), be(B**2-1, m)
    pools = [(invalid*256, 0), (invalid*255 + good, 0),
             (good + bytes(255*m), 0), (good*256, 1), (good*256, 256)]
    pools += [(rng.randbytes(m*256), 0) for _ in range(32)]
    mask = (1 << (B**2 - 1).bit_length()) - 1
    for pool, failure in pools:
        called = U(0)
        out = buf(m)
        status = lib.samplebytes(pool, failure, C.byref(called), out)
        assert called.value == (failure or 256)
        if failure:
            assert status == -2
            continue
        candidates = [integer(pool[i:i+m]) & mask for i in range(0, len(pool), m)]
        first = next((v for v in candidates if v < B**2), None)
        assert status == int(first is not None)
        if first is not None:
            assert integer(out) == first
    print(f'{profile}: {len(triples)} packs, translations and hash frames, '
          f'{len(numbers)} splits, 5 parses, {len(folds)} folds, {len(pools)} pools passed')


def run(small):
    with tempfile.TemporaryDirectory() as work:
        shared = Path(work) / 'codec.so'
        subprocess.run([os.environ.get('CC', 'cc'), '-std=c90', '-Wall', '-Wextra',
                        '-pedantic-errors', '-Werror', '-O3', '-fPIC', '-shared',
                        '-DCH_TEST_TINY', *(['-DCH_SMALL'] if small else []),
                        '-I', str(ROOT), str(HERE / 'codec.c'),
                        *(str(ROOT / f'{name}.c') for name in ('field', 'action', 'point', 'shake')),
                        '-o', str(shared)], check=True)
        lib = C.CDLL(str(shared))
        bind(lib)
        print('CH_SMALL' if small else 'Default limb configuration')
        test_shake(lib)
        for profile in [(0, 5, 7), (128, 379, 701), (192, 569, 607), (256, 739, 911)]:
            test_profile(lib, *profile)


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('Run without -O so assertions are active.')
    for small in (False, True):
        run(small)
