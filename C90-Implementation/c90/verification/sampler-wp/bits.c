/* Verification only. Include the exact library definitions via extract.py.
 * Each entry quantifies over the indicated input bytes. */
#include <assert.h>
#include "../../internal.h"
#include "selected.inc"

extern unsigned char nondet_byte(void);
extern unsigned nondet_unsigned(void);

void scalar_case(void)
{
    unsigned char x, y, d, a[2], b[2];
    unsigned bit, u;
    unsigned long mask;
    x = nondet_byte();
    y = nondet_byte();
    bit = nondet_unsigned() & 1U;
    mask = 0UL - (unsigned long)(bit & 1U);
    assert(mask == (bit ? ULONG_MAX : 0UL));
    assert((unsigned char)(x ^ (unsigned char)(((unsigned long)(x ^ y)) & mask))
           == (bit ? y : x));
    assert((unsigned char)(x & (unsigned char)mask) == (bit ? x : 0));
    u = (((unsigned)x - (unsigned)y - bit) >> 8) & 1U;
    assert(u == ((unsigned)x < (unsigned)y + bit));

    /* Tie the word equations to the original C statements. The low
     * byte pair in below supplies exactly the selected incoming borrow. */
    d = x;
    pick(&d, &y, 1, bit);
    assert(d == (bit ? y : x));
    d = x;
    keep(&d, 1, bit);
    assert(d == (bit ? x : 0));
    a[0] = x; a[1] = 0;
    b[0] = y; b[1] = (unsigned char)bit;
    assert(below(a, b, 2) == u);
}

#if PROFILE == 128
# define N 75
# define SK 38
# define SALT 438
#elif PROFILE == 192
# define N 104
# define SK 52
# define SALT 665
#elif PROFILE == 256
# define N 131
# define SK 66
# define SALT 894
#elif PROFILE == 0
# define N 3
# define SK 2
# define SALT 8
#else
# error Unknown profile
#endif
#ifdef EXPANDED
# define OFFSET SALT
# define LEN ((4*N + OFFSET + 7)/8)
#else
# define OFFSET 0
# define LEN SK
#endif
#define SKIP (8*LEN - OFFSET - 4*N)

typedef struct { unsigned char v[LEN]; } tape;
typedef struct { signed char v[CH_MAX_N]; } digits;
extern tape nondet_tape(void);
extern digits nondet_digits(void);

void exponent_case(void)
{
    tape raw, original;
    digits out, prior;
    ch_ctx ctx;
    unsigned i, start, byte, word, nibble;
    original = nondet_tape();
    raw = original;
    prior = nondet_digits();
    out = prior;
    ctx.n = N;
    assert(0 <= SKIP && SKIP < 8 && LEN <= CH_G_MAX && N <= CH_MAX_N);
    exponents(&ctx, out.v, raw.v, LEN, OFFSET);
    for (i = 0; i < N; ++i) {
        /* Read forward from the most significant end. Use the high
         * nibble of a two-byte window after removing leading padding.
         * The last window is padded with a zero byte if needed. */
        start = SKIP + 4U*i;
        byte = start / 8;
        assert(byte < LEN && start + 4 <= 8U*LEN - OFFSET);
        word = 256U * original.v[byte];
        if (byte + 1U < LEN) word += original.v[byte+1];
        nibble = (word >> (12U - start % 8U)) % 16U;
        assert(out.v[i] == (int)nibble-8);
        assert(-8 <= out.v[i] && out.v[i] <= 7);
    }
    for (i = N; i < CH_MAX_N; ++i) assert(out.v[i] == prior.v[i]);
    for (i = 0; i < LEN; ++i) assert(raw.v[i] == original.v[i]);
}
