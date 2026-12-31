/* CBMC checks of the frozen field.c helpers and their composition.
 * WORDS is a concrete count from the context layouts. All unused input
 * words may be arbitrary. Clients of the mathematical result use padded
 * inputs as required by the library interface. */
#include <assert.h>
#include "field.c"

#ifndef WORDS
#define WORDS CH_LIMBS
#endif
#if WORDS > CH_LIMBS || WORDS <= 0
#error Invalid active word count
#endif
#define BITS (WORDS * CH_W)

extern ch_num nondet_num(void);
typedef unsigned __CPROVER_bitvector[BITS] packed;
typedef unsigned __CPROVER_bitvector[BITS + 1] wide;

/* Little-endian independent interpretation of the active prefix. */
static packed val(const ch_num *a)
{
    packed r;
    assert(sizeof(r) == WORDS * sizeof(ch_word));
    memcpy(&r, a, sizeof r);
    return r;
}

static void padded(const ch_num *a)
{
    unsigned i;
    for (i = WORDS; i < CH_LIMBS; ++i) assert(!a->v[i]);
}

/* The low BITS computed by add_words and sub_words. */
void plus_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    (void)add_words(&r, &a, &b, WORDS);
    assert(val(&r) == (packed)(val(&a) + val(&b)));
}

void minus_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    (void)sub_words(&r, &a, &b, WORDS);
    assert(val(&r) == (packed)(val(&a) - val(&b)));
}

void borrow_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    unsigned long borrow = sub_words(&r, &a, &b, WORDS);
    assert(borrow == (val(&a) < val(&b)));
}

void carry_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    unsigned long carry = add_words(&r, &a, &b, WORDS);
    assert(carry == (((wide)val(&a) + (wide)val(&b)) >> BITS));
}

/* The integer wrappers run at full capacity and permit either output alias. */
#if WORDS == CH_LIMBS
void wrappers_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r, t;
    (void)add_words(&r, &a, &b, WORDS);
    ch_iadd(&t, &a, &b);
    assert(val(&t) == val(&r));
    t = a;
    ch_iadd(&t, &t, &b);
    assert(val(&t) == val(&r));
    t = b;
    ch_iadd(&t, &a, &t);
    assert(val(&t) == val(&r));
    (void)sub_words(&r, &a, &b, WORDS);
    ch_isub(&t, &a, &b);
    assert(val(&t) == val(&r));
    t = a;
    ch_isub(&t, &t, &b);
    assert(val(&t) == val(&r));
    t = b;
    ch_isub(&t, &a, &t);
    assert(val(&t) == val(&r));
}
#endif

void half_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), r;
    packed x, p;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    p = val(&ctx.p);
    x = val(&a);
    __CPROVER_assume((p & 1) == 1 && p > 2);
    __CPROVER_assume(p < ((packed)1 << (BITS - 2)));
    __CPROVER_assume(x < p);
    ch_half(&ctx, &r, &a);
    assert(val(&r) == (((x & 1) ? x+p : x) >> 1));
    padded(&r);
    ch_half(&ctx, &a, &a);
    assert(val(&a) == val(&r));
    padded(&a);
}

static void same_result(const ch_num *r, const ch_num *expected)
{
    assert(val(r) == val(expected));
    padded(r);
}

/* No oddness, spare-bit or canonical input assumptions are needed to
 * check the selection rules. Their modular interpretation in Lean uses
 * those hypotheses separately. */
extern unsigned nondet_unsigned(void);

void mask_case(void)
{
    ch_num t = nondet_num(), s = nondet_num(), r;
    unsigned bit = nondet_unsigned(), i;
    r = t;
    select_words(&r, &s, bit, WORDS);
    for (i = 0; i < WORDS; ++i)
        assert(r.v[i] == ((bit & 1U) ? s.v[i] : t.v[i]));
    for (i = WORDS; i < CH_LIMBS; ++i)
        assert(r.v[i] == t.v[i]);
}

void reduction_case(void)
{
    ch_ctx ctx;
    ch_num t = nondet_num(), difference, r;
    unsigned long borrow;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    borrow = sub_words(&difference, &t, &ctx.p, WORDS);
    r = t;
    reduce_once(&ctx, &r);
    select_words(&t, &difference, 1U - (unsigned)borrow, WORDS);
    same_result(&r, &t);
}

void fadd_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), expected, r;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    (void)add_words(&expected, &a, &b, WORDS);
    reduce_once(&ctx, &expected);
    ch_add(&ctx, &r, &a, &b);
    same_result(&r, &expected);
    r = a;
    ch_add(&ctx, &r, &r, &b);
    same_result(&r, &expected);
    r = b;
    ch_add(&ctx, &r, &a, &r);
    same_result(&r, &expected);
}

void fsub_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), difference, adjusted, r;
    unsigned long borrow;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    borrow = sub_words(&difference, &a, &b, WORDS);
    (void)add_words(&adjusted, &difference, &ctx.p, WORDS);
    select_words(&difference, &adjusted, (unsigned)borrow, WORDS);
    ch_sub(&ctx, &r, &a, &b);
    same_result(&r, &difference);
    r = a;
    ch_sub(&ctx, &r, &r, &b);
    same_result(&r, &difference);
    r = b;
    ch_sub(&ctx, &r, &a, &r);
    same_result(&r, &difference);
}

/* Direct packed equations, independent of the compositional drivers.
 * The two spare bits mean x+y and x+p fit in the active array. */
void modsum_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), r;
    packed x, y, p;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    p = val(&ctx.p);
    x = val(&a);
    y = val(&b);
    __CPROVER_assume((p & 1) == 1 && p > 2);
    __CPROVER_assume(p < ((packed)1 << (BITS - 2)));
    __CPROVER_assume(x < p && y < p);
    ch_add(&ctx, &r, &a, &b);
    assert(val(&r) == (x+y >= p ? x+y-p : x+y));
    padded(&r);
}

void moddiff_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), r;
    packed x, y, p;
    ctx.words = WORDS;
    ctx.p = nondet_num();
    p = val(&ctx.p);
    x = val(&a);
    y = val(&b);
    __CPROVER_assume((p & 1) == 1 && p > 2);
    __CPROVER_assume(p < ((packed)1 << (BITS - 2)));
    __CPROVER_assume(x < p && y < p);
    ch_sub(&ctx, &r, &a, &b);
    /* Convert the low difference to an unsigned canonical residue. */
    assert(val(&r) == (packed)((packed)(x-y) + (x < y ? p : 0)));
    padded(&r);
}
