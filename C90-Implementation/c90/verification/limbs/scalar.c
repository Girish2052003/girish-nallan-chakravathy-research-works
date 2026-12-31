/* Whole-function CBMC checks of public scalar and bit-scan operations.
 * packed reflects the tested Linux little-endian arrays. */
#include <assert.h>
#include "field.c"
#define BITS (CH_LIMBS * CH_W)
#define BASE (1UL << CH_W)
typedef unsigned __CPROVER_bitvector[BITS] packed;

extern ch_num nondet_num(void);
extern unsigned nondet_unsigned(void);

static packed value(const ch_num *a)
{
    packed r;
    assert(sizeof(r) == sizeof(*a));
    memcpy(&r, a, sizeof r);
    return r;
}

void at_case(void)
{
    ch_num a = nondet_num();
    unsigned i = nondet_unsigned();
    int out = ch_at(&a, i);
    if (i < BITS)
        assert(out == (int)((value(&a) >> i) & 1));
    else
        assert(out == 0);
}

/* In addition to this highest bit check, at_case checks every returned
 * bit against an independent unsigned word of the full array width. */
void bits_case(void)
{
    ch_num a = nondet_num();
    unsigned i = nondet_unsigned();
    unsigned k = ch_bits(&a);
    assert(k <= BITS);
    assert((k == 0) == (value(&a) == 0));
    if (k) assert(ch_at(&a, k-1) == 1);
    if (i >= k) assert(ch_at(&a, i) == 0);
}

void scalar_case(void)
{
    ch_num a = nondet_num(), s;
    unsigned x = nondet_unsigned();
    ch_set(&s, x);
    assert(value(&s) == x);
    assert(ch_zero(&a) == (value(&a) == 0));
}

void select_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    unsigned x = nondet_unsigned();
    r = a;
    ch_select(&r, &b, x);
    assert(value(&r) == ((x & 1U) ? value(&b) : value(&a)));
}

void compare_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    unsigned long lt, gt;
    lt = sub_words(&r, &a, &b, CH_LIMBS);
    gt = sub_words(&r, &b, &a, CH_LIMBS);
    assert(ch_lt(&a, &b) == lt);
    assert(ch_cmp(&a, &b) == (int)gt - (int)lt);
}

/* Unsigned word facts used by the division and halving recurrences. */
void word_case(void)
{
    unsigned long x = (ch_word)nondet_unsigned();
    unsigned long y = (ch_word)nondet_unsigned();
    unsigned long c = nondet_unsigned() & 1U;
    assert(((x << CH_W) | y) == x * BASE + y);
    assert(((x >> 1) | (c << (CH_W-1))) == x / 2 + c*(BASE / 2));
    assert((x & 1UL) == x % 2);
    assert(((x >> 1) | (c << (CH_W-1))) < BASE);
}

/* Independent, non-aliasing scan using a radix and quotient/remainder. */
void scale_case(void)
{
    ch_num a = nondet_num(), r;
    unsigned x = (ch_word)nondet_unsigned();
    unsigned i;
    unsigned long carry = 0, t;
    r = a;
    ch_scale(&r, x);
    for (i = 0; i < CH_LIMBS; ++i) {
        t = (unsigned long)x * a.v[i] + carry;
        assert(r.v[i] == t % BASE);
        carry = t / BASE;
    }
}

void divide_case(void)
{
    ch_num a = nondet_num(), r;
    unsigned x = (ch_word)nondet_unsigned();
    unsigned i, tail;
    unsigned long rem = 0, t;
    __CPROVER_assume(x != 0);
    r = a;
    tail = ch_div(&r, x);
    for (i = CH_LIMBS; i > 0; --i) {
        t = (rem << CH_W) | a.v[i-1];
        assert(r.v[i-1] == (ch_word)(t / x));
        rem = t % x;
    }
    assert(tail == (unsigned)rem);
}

void divhalf_case(void)
{
    ch_num a = nondet_num(), r;
    unsigned rem;
    r = a;
    rem = ch_div(&r, 2);
    assert(value(&r) == value(&a) >> 1);
    assert(rem == (value(&a) & 1));
}

