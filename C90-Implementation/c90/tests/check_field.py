"""Cross-check the C90 fixed-width arithmetic against Python integers.
Run with Python 3.10+ and a Unix-like C compiler. Use public test data only.
No Python is required by the C90 library itself.
"""
from pathlib import Path
import ctypes as C
from math import isqrt, prod
import os
import random
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
if not (ROOT / 'field.c').exists():
    ROOT = ROOT.parent
PROFILES = [(0, 5, 7), (128, 379, 701), (192, 569, 607), (256, 739, 911)]


def compare(width):
    class Number(C.Structure):
        _fields_ = [('v', (C.c_uint if width == 32 else C.c_ushort) * ((1030 + width - 1) // width))]

    class Context(C.Structure):
        _fields_ = [('n', C.c_uint), ('primes', C.c_uint * 131),
                    ('words', C.c_uint), ('profile', C.c_uint), ('salt_bits', C.c_uint),
                    ('sizes', C.c_size_t * 4),
                    *((name, Number) for name in ('p', 'order', 'half', 'one', 'two', 'rr')),
                    ('factor', C.c_uint if width == 32 else C.c_ushort)]

    def number(x):
        if not 0 <= x < (1 << capacity):
            raise ValueError('test operand outside fixed-width range')
        n = Number()
        for i in range(len(n.v)):
            n.v[i] = x & mask
            x >>= width
        return n

    def integer(n):
        return sum(d << (i * width) for i, d in enumerate(n.v))

    mask = (1 << width) - 1
    capacity = len(Number().v) * width
    rng = random.Random(9018)
    ref = C.byref
    with tempfile.TemporaryDirectory() as work:
        so = Path(work) / 'field.so'
        probe = Path(work) / 'probe.c'
        probe.write_text('#include "internal.h"\nunsigned field_width(void) { return CH_W; }\n'
                         'unsigned context_size(void) { return (unsigned)sizeof(ch_ctx); }\n')
        subprocess.run([os.environ.get('CC', 'cc'), '-std=c90', '-O3', '-Wall', '-Wextra',
                        '-pedantic-errors', '-Werror', '-fPIC', '-shared', '-DCH_TEST_TINY',
                        *(['-DCH_SMALL'] if width == 16 else []), '-I', str(ROOT),
                        str(ROOT / 'field.c'), str(probe), '-o', str(so)], check=True)
        lib = C.CDLL(str(so))
        if lib.field_width() != width or C.sizeof(Context) != lib.context_size():
            raise RuntimeError('The test driver requires 32-bit unsigned int and >=64-bit unsigned long.')
        for name in ('ch_add', 'ch_sub', 'ch_mul', 'ch_half', 'ch_mont', 'ch_norm', 'ch_sqr',
                     'ch_set', 'ch_scale', 'ch_read', 'ch_write', 'ch_select', 'ch_iadd', 'ch_isub'):
            getattr(lib, name).restype = None

        for profile, top, last in PROFILES:
            primes = [i for i in range(3, top + 1, 2)
                      if all(i % j for j in range(2, isqrt(i) + 1))] + [last]
            p = 4 * prod(primes) - 1
            ctx = Context()
            c = ref(ctx)
            assert lib.ch_init(c, profile)
            assert ctx.n == len(primes) and list(ctx.primes[:ctx.n]) == primes
            assert ctx.words == (p.bit_length() + width - 1) // width
            R = 1 << (width * ctx.words)
            assert p < R // 4
            assert (ctx.factor * p + 1) & mask == 0
            assert [integer(getattr(ctx, k)) for k in ('p', 'order', 'half', 'one', 'two', 'rr')] == [
                p, p+1, (p+1)//2, R % p, (2*R) % p, (R*R) % p]
            assert lib.ch_bits(ref(ctx.p)) == p.bit_length()
            assert all(lib.ch_at(ref(ctx.p), i) == (p >> i) & 1 for i in range(capacity))
            threshold = isqrt(4 * p)
            for x in (0, 1, threshold - 1, threshold, threshold + 1, p-1, p, p+1, 2**capacity-1):
                assert bool(lib.ch_bound(c, ref(number(x)))) == (x*x > 4*p)
            values = [0, 1, 2, p//2, p//2+1, p-2, p-1,
                      *[v for k in range(width, p.bit_length(), width) for v in (2**k-1,2**k,2**k+1)]]
            cases = [(x,y) for x in values[:7] for y in values[:7]]
            cases += [(x, rng.randrange(p)) for x in values]
            cases += [(rng.randrange(p),rng.randrange(p)) for i in range(200)]
            if profile == 0:
                cases += [(x,x) for x in range(p)]
            for i, (x, y) in enumerate(cases):
                X, Y = number(x), number(y)
                assert lib.ch_cmp(ref(X), ref(Y)) == (x > y) - (x < y)
                assert lib.ch_zero(ref(X)) == (x == 0)
                data = x.to_bytes((p.bit_length()+7)//8, 'big')
                Z = Number()
                lib.ch_read(ref(Z), data, C.c_size_t(len(data)))
                assert integer(Z) == x
                output = C.create_string_buffer(len(data))
                lib.ch_write(output, C.c_size_t(len(data)), ref(Z))
                assert bytes(output) == data
                lib.ch_iadd(ref(Z), ref(X), ref(Y))
                assert integer(Z) == x + y
                lib.ch_isub(ref(Z), ref(Z), ref(Y))
                assert integer(Z) == x
                divisor = primes[i % len(primes)]
                remainder = lib.ch_div(ref(Z), divisor)
                assert (integer(Z), remainder) == divmod(x, divisor)
                lib.ch_scale(ref(Z), divisor)
                assert integer(Z) == x-remainder
                lib.ch_mont(c, ref(X), ref(X))
                lib.ch_mont(c, ref(Y), ref(Y))
                assert integer(X) == x*R%p and integer(Y) == y*R%p
                for op, result in [(lib.ch_add, x+y), (lib.ch_sub, x-y), (lib.ch_mul, x*y)]:
                    for side in (0,1,2):
                        tmp = [Number(),Number.from_buffer_copy(X),Number.from_buffer_copy(Y)]
                        out = tmp[side]
                        op(c,ref(out),ref(tmp[1]),ref(tmp[2]))
                        assert integer(out) == result*R % p
                lib.ch_sqr(c,ref(X),ref(X))
                assert integer(X) == x*x*R%p
                lib.ch_half(c,ref(X),ref(X))
                assert integer(X) == x*x*R*((p+1)//2)%p
                lib.ch_norm(c,ref(X),ref(X))
                assert integer(X) == x*x*((p+1)//2)%p
                if i < 50 or profile == 0:
                    assert lib.ch_leg(c,ref(Y)) == (0 if y == 0 else
                             1 if pow(y,(p-1)//2,p) == 1 else -1)
                    assert bool(lib.ch_inv(c,ref(Y),ref(Y))) == (y != 0)
                    assert integer(Y) == pow(y,p-2,p)*R%p
            print(f'{profile}: {width}-bit limbs, {len(cases)} pairs passed')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('Run without -O so assertions are active.')
    for bits in (32,16):
        compare(bits)
