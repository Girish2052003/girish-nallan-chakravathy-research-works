/* CBMC cutpoints for the actual append and pop bodies. */
#include <assert.h>
#include "field.c"
#ifndef DIGIT
#define DIGIT CH_PK_MAX
#endif
#ifndef BYTES
#define BYTES CH_CT_MAX
#endif
typedef struct { unsigned char v[CH_CT_MAX]; } buffer;
typedef unsigned __CPROVER_bitvector[CH_LIMBS*CH_W] packed;
extern unsigned nondet_unsigned(void);
/* Every legal index lies in [0,497]. Nine bits still cover all
 * of them, without introducing impossible 32-bit or 64-bit sizes. */
static size_t nondet_size(void)
{
    return (size_t)(nondet_unsigned() & 511U);
}
extern buffer nondet_buffer(void);
extern ch_num nondet_num(void);

static packed value(const ch_num *x)
{
    packed r;
    assert(sizeof(r) == sizeof(x->v));
    memcpy(&r, x->v, sizeof r);
    return r;
}

void setup_case(void)
{
    ch_ctx ctx;
    ch_num input = nondet_num();
    const ch_num *v = &input;
    const ch_ctx *c = &ctx;
    unsigned char b[CH_PK_MAX], out[CH_CT_MAX];
    size_t i, n = BYTES, m;
    packed x, y;
    ctx.sizes.pk_bytes = DIGIT;
    ctx.half = nondet_num();
    assert(DIGIT <= CH_PK_MAX && DIGIT <= BYTES && BYTES <= CH_CT_MAX);
    assert(DIGIT * 8 <= CH_LIMBS * CH_W);
#include "start.inc"
    assert(m == DIGIT);
    x = value(&ctx.half);
    y = value(v);
    for (i = 0; i < DIGIT; ++i) {
        assert(b[m-1-i] == (unsigned char)(x >> (8*i)));
        assert(out[n-1-i] == (unsigned char)(y >> (8*i)));
    }
    for (i = 0; i < n-m; ++i) assert(!out[i]);
}

void finish_case(void)
{
    buffer prior = nondet_buffer(), initial = nondet_buffer(), target;
    unsigned char *acc = target.v;
    unsigned char out[CH_CT_MAX];
    size_t n = BYTES, i;
    target = initial;
    memcpy(out, prior.v, sizeof out);
#include "finish.inc"
    for (i = 0; i < n; ++i) assert(acc[i] == prior.v[i]);
    for (i = n; i < CH_CT_MAX; ++i) assert(acc[i] == initial.v[i]);
    for (i = 0; i < sizeof out; ++i) assert(!out[i]);
}

/* The index constraints cover every public length up to the C bounds,
 * including the last byte in a truncated row. No position is sampled. */
void multiply_case(void)
{
    unsigned char *out, prior, unaffected;
    unsigned char *acc, *b;
    size_t n = nondet_size(), m = nondet_size();
    size_t i = nondet_size(), j = nondet_size(), watch = nondet_size();
    unsigned in = nondet_unsigned(), carry, t;
    __CPROVER_assume(n <= CH_CT_MAX && m <= CH_PK_MAX && m <= n);
    __CPROVER_assume(i < n && j < m && i+j < n);
    __CPROVER_assume(in < 256 && watch < n);
    carry = in;
    acc = __CPROVER_allocate(n, 0);
    b = __CPROVER_allocate(m, 0);
    assert(acc != NULL && b != NULL);
    __CPROVER_havoc_object(acc);
    __CPROVER_havoc_object(b);
    out = __CPROVER_allocate(n, 0);
    assert(out != NULL);
    __CPROVER_havoc_object(out);
    prior = out[n-1-i-j];
    unaffected = out[watch];
#include "multiply.inc"
    assert(t == (unsigned)acc[n-1-i] * b[m-1-j] +
                prior + in);
    assert(t <= 65535U && carry == t / 256U && carry < 256U);
    assert(out[n-1-i-j] == t % 256U);
    assert(watch == n-1-i-j || out[watch] == unaffected);
}

void propagate_case(void)
{
    unsigned char *out, prior, unaffected;
    size_t n = nondet_size(), i = nondet_size(), j = nondet_size();
    size_t watch = nondet_size(), k;
    unsigned in = nondet_unsigned(), carry, t;
    __CPROVER_assume(n <= CH_CT_MAX && i < n && j < n && i+j < n);
    __CPROVER_assume(in < 256 && watch < n);
    k = n-1-i-j;
    carry = in;
    out = __CPROVER_allocate(n, 0);
    assert(out != NULL);
    __CPROVER_havoc_object(out);
    prior = out[n-1-i-j];
    unaffected = out[watch];
#include "propagate.inc"
    assert(t == (unsigned)prior + in);
    assert(t <= 510U && carry == t / 256U && carry < 2U);
    assert(out[k] == t % 256U && i+j <= n);
    assert(watch == k || out[watch] == unaffected);
}

static void same(const ch_num *x, const ch_num *y)
{
    unsigned k;
    for (k = 0; k < CH_LIMBS; ++k) assert(x->v[k] == y->v[k]);
}

/* Addition of a bit to the active array after doubling only changes
 * the lowest word. The full packed value is taken modulo the capacity. */
void inject_case(void)
{
    ch_num input = nondet_num(), t, fixed;
    unsigned bit = nondet_unsigned() & 1U;
    ch_iadd(&t, &input, &input);
    assert((t.v[0] & 1U) == 0);
    fixed = t;
    fixed.v[0] |= (ch_word)bit;
    assert(value(&fixed) == (packed)(value(&t) + bit));
}

/* Advance one abstract bit with an independent difference and borrow,
 * then select the reduced array. Both candidates are kept separate. */
static unsigned advance(ch_num *v, const ch_num *base, unsigned bit)
{
    ch_num sum, difference;
    unsigned long borrow;
    (void)add_words(&sum, v, v, CH_LIMBS);
    sum.v[0] |= (ch_word)bit;
    borrow = sub_words(&difference, &sum, base, CH_LIMBS);
    select_words(&sum, &difference, 1U-(unsigned)borrow, CH_LIMBS);
    *v = sum;
    return 1U-(unsigned)borrow;
}

void bit_case(void)
{
    ch_ctx ctx;
    const ch_ctx *c = &ctx;
    buffer source = nondet_buffer();
    unsigned char *a = source.v;
    ch_num initial = nondet_num(), rem, t, u, *v = &rem;
    size_t i = nondet_size();
    unsigned j = nondet_unsigned(), start = nondet_unsigned(), q, bit, ge;
    unsigned expected, picked;
    __CPROVER_assume(i < CH_CT_MAX && j > 0 && j <= 8 && start < 128);
    ctx.half = nondet_num();
    rem = initial;
    q = start;
#include "bit.inc"
    picked = ((unsigned)source.v[i] / (1U << (j-1))) % 2;
    expected = advance(&initial, &ctx.half, bit);
    assert(bit == picked && ge == expected);
    assert(q == 2*start + expected && q < 256U);
    same(v, &initial);
}

/* Whole byte frame. The arithmetic for each of the eight individual
 * updates is checked by bit_case with arbitrary q < 128 and j in 1..8. */
void byte_case(void)
{
    ch_ctx ctx;
    const ch_ctx *c = &ctx;
    unsigned char *a, unaffected;
    ch_num rem = nondet_num(), t, u, *v = &rem;
    size_t i = nondet_size(), watch = nondet_size(), n = nondet_size();
    unsigned j, bit, ge, q;
    __CPROVER_assume(i < n && watch < n && n <= CH_CT_MAX);
    a = __CPROVER_allocate(n, 0);
    assert(a != NULL);
    __CPROVER_havoc_object(a);
    unaffected = a[watch];
    ctx.half = nondet_num();
#include "byte.inc"
    assert(a[i] == (unsigned char)q);
    assert(watch == i || a[watch] == unaffected);
}

/* At one slot, check the eight arithmetic transitions together,
 * including the digit order, quotient store and complete remainder. */
void slot_case(void)
{
    ch_ctx ctx;
    const ch_ctx *c = &ctx;
    unsigned char original = (unsigned char)nondet_unsigned(), a[1];
    ch_num initial = nondet_num(), rem, t, u, *v = &rem;
    size_t i = 0;
    unsigned j, bit, ge, q, k, expected = 0, picked;
    a[0] = original;
    ctx.half = nondet_num();
    rem = initial;
#include "byte.inc"
    for (k = 0; k < 8; ++k) {
        picked = ((unsigned)original >> (7-k)) & 1U;
        expected = 2*expected + advance(&initial, &ctx.half, picked);
    }
    assert(q == expected);
    assert(a[i] == (unsigned char)expected);
    same(v, &initial);
}

void clear_case(void)
{
    ch_num t = nondet_num(), u = nondet_num(), rem = nondet_num(), *v = &rem;
    unsigned i;
#include "initialize.inc"
    for (i = 0; i < CH_LIMBS; ++i) assert(v->v[i] == 0);
#include "clear.inc"
    for (i = 0; i < CH_LIMBS; ++i)
        assert(t.v[i] == 0 && u.v[i] == 0 && v->v[i] == 0);
}
