/* SG-DIFRA Chord KEM v1. Reconstructed C90 arithmetic.
 * Integers use CH_LIMBS little-endian base-B digits, B = 2^CH_W.
 * Field operands are canonical residues with all unused limbs zero.
 * Initialization requires p < B^words / 4. Scalar products used to
 * assemble the order and cofactors are bounded by p+1. */
#include "internal.h"
#include <string.h>

#define LOW(x) ((ch_word)((x) & CH_MASK))

void ch_clear(void *p, size_t len)
{
    volatile unsigned char *q = (volatile unsigned char *)p;
    while (len != 0) {
        *q++ = 0;
        --len;
    }
}

void ch_set(ch_num *a, unsigned x)
{
    unsigned i;
    unsigned long y;
    y = x;
    for (i = 0; i < CH_LIMBS; ++i) {
        a->v[i] = LOW(y);
        y >>= CH_W;
    }
}

static void select_words(ch_num *dst, const ch_num *src, unsigned bit,
                         unsigned n)
{
    volatile unsigned long opaque;
    unsigned long mask, x;
    unsigned i;

    opaque = 0UL - (unsigned long)(bit & 1U);
    mask = opaque;
    for (i = 0; i < n; ++i) {
        x = dst->v[i];
        dst->v[i] = (ch_word)(x ^ ((x ^ src->v[i]) & mask));
    }
}

void ch_select(ch_num *dst, const ch_num *src, unsigned bit)
{
    select_words(dst, src, bit, CH_LIMBS);
}

/* For base B = 2^CH_W, a minus b minus borrow lies in [-B, B-1].
 * After unsigned wrap, bit CH_W is exactly the borrow. */
unsigned ch_lt(const ch_num *a, const ch_num *b)
{
    unsigned i;
    unsigned long borrow, t;

    borrow = 0;
    for (i = 0; i < CH_LIMBS; ++i) {
        t = (unsigned long)a->v[i] - b->v[i] - borrow;
        borrow = (t >> CH_W) & 1UL;
    }
    return (unsigned)borrow;
}

int ch_cmp(const ch_num *a, const ch_num *b)
{
    return (int)ch_lt(b, a) - (int)ch_lt(a, b);
}

int ch_zero(const ch_num *a)
{
    unsigned i;
    unsigned long v;

    v = 0;
    for (i = 0; i < CH_LIMBS; ++i)
        v |= a->v[i];
    return (int)(((v - 1UL) >> CH_W) & 1UL);
}

unsigned ch_bits(const ch_num *a)
{
    unsigned n, k;
    ch_word w;
    n = CH_LIMBS;
    while (n > 0 && a->v[n - 1] == 0)
        --n;
    if (n == 0) return 0;
    w = a->v[n - 1];
    k = (n - 1) * CH_W;
    while (w != 0) {
        ++k;
        w >>= 1;
    }
    return k;
}

int ch_at(const ch_num *a, unsigned i)
{
    if (i >= CH_LIMBS * CH_W) return 0;
    return (int)((a->v[i / CH_W] >> (i % CH_W)) & 1U);
}

void ch_read(ch_num *a, const unsigned char *in, size_t len)
{
    size_t i;
    unsigned k;
    ch_set(a, 0);
    for (i = 0; i < len && i < CH_LIMBS * (CH_W / 8); ++i) {
        k = (unsigned)(i % (CH_W / 8)) * 8;
        a->v[i / (CH_W / 8)] |= LOW((unsigned long)in[len - 1 - i] << k);
    }
}

void ch_write(unsigned char *out, size_t len, const ch_num *a)
{
    size_t i;
    unsigned k;
    for (i = 0; i < len; ++i) {
        k = (unsigned)(i % (CH_W / 8)) * 8;
        out[len - 1 - i] = i < CH_LIMBS * (CH_W / 8)
            ? (unsigned char)(a->v[i / (CH_W / 8)] >> k) : 0;
    }
}

/* x is a public multiplier below B. The caller bounds the product. */
void ch_scale(ch_num *a, unsigned x)
{
    unsigned i;
    unsigned long carry, t;
    carry = 0;
    for (i = 0; i < CH_LIMBS; ++i) {
        t = (unsigned long)a->v[i] * x + carry;
        a->v[i] = LOW(t);
        carry = t >> CH_W;
    }
}

/* Public division by small positive factors. */
unsigned ch_div(ch_num *a, unsigned x)
{
    int i;
    unsigned long r;
    r = 0;
    for (i = CH_LIMBS - 1; i >= 0; --i) {
        r = (r << CH_W) | a->v[i];
        a->v[i] = (ch_word)(r / x);
        r %= x;
    }
    return (unsigned)r;
}

/* Return the carry or borrow, respectively. All arithmetic involving
 * word products or intentional wrap uses unsigned long. */
static unsigned long add_words(ch_num *r, const ch_num *a, const ch_num *b,
                               unsigned n)
{
    unsigned i;
    unsigned long t, carry;
    carry = 0;
    for (i = 0; i < n; ++i) {
        t = (unsigned long)a->v[i] + b->v[i] + carry;
        r->v[i] = LOW(t);
        carry = t >> CH_W;
    }
    return carry;
}

static unsigned long sub_words(ch_num *r, const ch_num *a, const ch_num *b,
                               unsigned n)
{
    unsigned i;
    unsigned long t, borrow;
    borrow = 0;
    for (i = 0; i < n; ++i) {
        t = (unsigned long)a->v[i] - b->v[i] - borrow;
        r->v[i] = LOW(t);
        borrow = (t >> CH_W) & 1UL;
    }
    return borrow;
}

void ch_iadd(ch_num *out, const ch_num *a, const ch_num *b)
{
    (void)add_words(out, a, b, CH_LIMBS);
}

void ch_isub(ch_num *out, const ch_num *a, const ch_num *b)
{
    (void)sub_words(out, a, b, CH_LIMBS);
}

static void pad(ch_num *r, unsigned n)
{
    while (n < CH_LIMBS) r->v[n++] = 0;
}

/* r < 2 p with at least two spare bits in the active array. */
static void reduce_once(const ch_ctx *c, ch_num *r)
{
    ch_num t;
    unsigned borrow;
    borrow = (unsigned)sub_words(&t, r, &c->p, c->words);
    select_words(r, &t, 1U - borrow, c->words);
    pad(r, c->words);
}

void ch_add(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    (void)add_words(r, a, b, c->words);
    reduce_once(c, r);
}

void ch_sub(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    ch_num t;
    unsigned borrow;
    borrow = (unsigned)sub_words(r, a, b, c->words);
    (void)add_words(&t, r, &c->p, c->words);
    select_words(r, &t, borrow, c->words);
    pad(r, c->words);
}

void ch_half(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    ch_num t;
    unsigned i;
    unsigned long digit, carry;
    (void)add_words(&t, a, &c->p, c->words);
    select_words(&t, a, 1U - (a->v[0] & 1U), c->words);
    carry = 0;
    for (i = c->words; i > 0; --i) {
        digit = t.v[i - 1];
        r->v[i - 1] = LOW((digit >> 1) | (carry << (CH_W - 1)));
        carry = digit & 1UL;
    }
    pad(r, c->words);
}

/* CIOS Montgomery multiplication, allowing either input to alias r.
 * Each scan adds a product, a limb and a carry, bounded by B^2-1.
 * If t < 2p before an iteration, the combined numerator is below 2Bp.
 * Its low digit cancels and the upper digit fits because 2p < B^words.
 * For all valid inputs t remains below 2p, so one subtraction suffices. */
void ch_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    ch_num t;
    unsigned i, j, n;
    unsigned long carry, high, z, m, x;
    n = c->words;
    ch_set(&t, 0);
    for (i = 0; i < n; ++i) {
        x = a->v[i];
        carry = 0;
        for (j = 0; j < n; ++j) {
            z = x * b->v[j] + t.v[j] + carry;
            t.v[j] = LOW(z);
            carry = z >> CH_W;
        }
        high = carry;
        m = LOW((unsigned long)t.v[0] * c->factor);
        z = m * c->p.v[0] + t.v[0];
        carry = z >> CH_W;
        for (j = 1; j < n; ++j) {
            z = m * c->p.v[j] + t.v[j] + carry;
            t.v[j - 1] = LOW(z);
            carry = z >> CH_W;
        }
        t.v[n - 1] = LOW(high + carry);
    }
    reduce_once(c, &t);
    *r = t;
}

void ch_sqr(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    ch_mul(c, r, a, a);
}

void ch_mont(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    ch_mul(c, r, a, &c->rr);
}

void ch_norm(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    ch_num u;
    ch_set(&u, 1);
    ch_mul(c, r, a, &u);
}

/* Exponents here are public functions of the selected profile. */
static void power(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *k)
{
    unsigned i;
    ch_num y;
    y = c->one;
    for (i = ch_bits(k); i > 0; --i) {
        ch_sqr(c, &y, &y);
        if (ch_at(k, i - 1))
            ch_mul(c, &y, &y, a);
    }
    *r = y;
}

int ch_inv(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    ch_num k;
    int ok;

    ok = 1 - ch_zero(a);
    ch_set(&k, 2);
    ch_isub(&k, &c->p, &k);
    power(c, r, a, &k);
    return ok;
}

int ch_leg(const ch_ctx *c, const ch_num *a)
{
    ch_num k, z;
    ch_set(&k, 1);
    ch_isub(&k, &c->half, &k);
    power(c, &z, a, &k);
    ch_isub(&z, &z, &c->one);
    return 2 * ch_zero(&z) - 1 + ch_zero(a);
}

int ch_get_sizes(unsigned profile, ch_sizes *s)
{
    if (!s)
        return CH_INVALID;
    switch (profile) {
    case 128:
        s->pk_bytes = 65; s->sk_bytes = 38;
        s->ct_bytes = 250; s->m_bytes = 130;
        break;
    case 192:
        s->pk_bytes = 97; s->sk_bytes = 52;
        s->ct_bytes = 374; s->m_bytes = 194;
        break;
    case 256:
        s->pk_bytes = 129; s->sk_bytes = 66;
        s->ct_bytes = 498; s->m_bytes = 258;
        break;
#ifdef CH_TEST_TINY
    case 0:
        s->pk_bytes = 1; s->sk_bytes = 2;
        s->ct_bytes = 4; s->m_bytes = 2;
        break;
#endif
    default:
        return CH_INVALID;
    }
    return CH_OK;
}

int ch_init(ch_ctx *c, unsigned profile)
{
    unsigned top, last, i, j;
    unsigned long u;
    ch_num z;
    memset(c, 0, sizeof *c);
    if (ch_get_sizes(profile, &c->sizes) != CH_OK)
        return 0;
    c->profile = profile;
    switch (profile) {
    case 128: top = 379; last = 701; break;
    case 192: top = 569; last = 607; break;
    case 256: top = 739; last = 911; break;
#ifdef CH_TEST_TINY
    case 0: top = 5; last = 7; break;
#endif
    default: return 0;
    }
    for (i = 3; i <= top; i += 2) {
        for (j = 3; j * j <= i && i % j != 0; j += 2)
            ;
        if (j * j > i)
            c->primes[c->n++] = i;
    }
    c->primes[c->n++] = last;
    c->salt_bits = profile ? 4 * profile + 1 - c->n : 8;
    ch_set(&c->order, 4);
    for (i = 0; i < c->n; ++i)
        ch_scale(&c->order, c->primes[i]);
    c->half = c->order;
    (void)ch_div(&c->half, 2);
    ch_set(&z, 1);
    ch_isub(&c->p, &c->order, &z);
    c->words = (ch_bits(&c->p) + CH_W - 1) / CH_W;
    if (ch_bits(&c->p) + 2 > c->words * CH_W)
        return 0;
    /* Hensel lift the odd low word's inverse, doubling precision. */
    u = 1;
    for (i = 1; i < CH_W; i *= 2)
        u = LOW(u * (2UL - c->p.v[0] * u));
    c->factor = LOW(0UL - u);
    for (i = 0; i < c->words * CH_W; ++i)
        ch_add(c, &z, &z, &z);
    c->one = z;
    ch_add(c, &c->two, &z, &z);
    for (i = 0; i < c->words * CH_W; ++i)
        ch_add(c, &z, &z, &z);
    c->rr = z;
    return 1;
}

/* Public validator. Compare the full square with 4p without truncation. */
int ch_bound(const ch_ctx *c, const ch_num *a)
{
    ch_word square[2 * CH_LIMBS];
    ch_num target;
    unsigned i, j;
    unsigned long carry, z;
    memset(square, 0, sizeof square);
    for (i = 0; i < CH_LIMBS; ++i) {
        carry = 0;
        for (j = 0; j < CH_LIMBS; ++j) {
            z = (unsigned long)a->v[i] * a->v[j] + square[i + j] + carry;
            square[i + j] = LOW(z);
            carry = z >> CH_W;
        }
        square[i + CH_LIMBS] = LOW(carry);
    }
    target = c->p;
    ch_scale(&target, 4);
    for (i = 2 * CH_LIMBS; i > CH_LIMBS; --i)
        if (square[i - 1] != 0) return 1;
    for (; i > 0; --i) {
        if (square[i - 1] != target.v[i - 1])
            return square[i - 1] > target.v[i - 1];
    }
    return 0;
}
#undef LOW
