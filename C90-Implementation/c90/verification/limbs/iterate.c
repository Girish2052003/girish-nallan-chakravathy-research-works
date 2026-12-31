/* CIOS body and independent two-row check. Compile as a CBMC driver, or
 * use -DNATIVE to test the bridge on public deterministic C90 fixtures. */
#include <assert.h>
#include "field.c"

#ifndef WORDS
#define WORDS CH_LIMBS
#endif
#if WORDS > CH_LIMBS || WORDS <= 0
#error Invalid active word count
#endif

#ifdef NATIVE
#include <stdio.h>
static unsigned nonce = 1U;
static unsigned nondet_unsigned(void)
{
    nonce = nonce * 1103515245U + 12345U;
    return nonce;
}
static ch_num nondet_num(void)
{
    ch_num a;
    unsigned j;
    for (j = 0; j < CH_LIMBS; ++j)
        a.v[j] = (ch_word)(nondet_unsigned() & CH_MASK);
    return a;
}
#else
extern unsigned nondet_unsigned(void);
extern ch_num nondet_num(void);
#endif

/* Same declarations and inputs at the start of one outer iteration.
 * i ranges over every active position and prior is arbitrary. */
static ch_num iteration(const ch_ctx *c, const ch_num *a, const ch_num *b,
                        unsigned i, ch_num prior)
{
    ch_num t;
    unsigned j, n;
    unsigned long carry, high, z, m, x;
    n = c->words;
    t = prior;
#include "iteration.inc"
    return t;
}

/* Return the high carry and ALL low digits of an independent, out-of-place
 * multiply-add pass. In particular keep the otherwise discarded digit. */
static unsigned long row(ch_num *out, ch_word x, const ch_num *y,
                         const ch_num *prior)
{
    unsigned j;
    unsigned long z, carry;
    carry = 0;
    for (j = 0; j < WORDS; ++j) {
        z = (unsigned long)x * y->v[j] + prior->v[j] + carry;
        out->v[j] = (ch_word)z;
        carry = z >> CH_W;
    }
    return carry;
}

void round_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), prior = nondet_num();
    ch_num after, first, second;
    ch_ctx c;
    unsigned i = nondet_unsigned(), j;
    unsigned long h, k;
    ch_word m;
    c.words = WORDS;
    c.p = nondet_num();
    c.factor = (ch_word)nondet_unsigned();
#ifdef NATIVE
    i %= WORDS;
#else
    __CPROVER_assume(i < WORDS);
#endif
    assert(sizeof(ch_word) * CHAR_BIT == CH_W);
    assert(sizeof(unsigned long) * CHAR_BIT >= 2 * CH_W);
    after = iteration(&c, &a, &b, i, prior);
    h = row(&first, a.v[i], &b, &prior);
    m = (ch_word)((unsigned long)first.v[0] * c.factor);
    k = row(&second, m, &c.p, &first);
    for (j = 1; j < WORDS; ++j)
        assert(after.v[j-1] == second.v[j]);
    assert(after.v[WORDS-1] == (ch_word)(h + k));
    for (j = WORDS; j < CH_LIMBS; ++j)
        assert(after.v[j] == prior.v[j]);
}

/* The intact C function is checked separately, including in-place output.
 * The conclusions here concern array/pointer safety and zero padding. */
void multiplication_case(void)
{
    ch_ctx c;
    ch_num a = nondet_num(), b = nondet_num(), t;
    unsigned j;
    c.words = WORDS;
    c.p = nondet_num();
    c.factor = (ch_word)nondet_unsigned();
    ch_set(&t, 0);
    for (j = 0; j < CH_LIMBS; ++j) assert(t.v[j] == 0);
    ch_mul(&c, &a, &a, &b);
    for (j = WORDS; j < CH_LIMBS; ++j) assert(a.v[j] == 0);
}

#ifdef NATIVE
int main(void)
{
    unsigned i;
    for (i = 0; i < 8192; ++i) round_case();
    multiplication_case();
    printf("C90 reference and extracted body agree for 8192 fixtures, %u x %u bits\n",
           (unsigned)WORDS, (unsigned)CH_W);
    return 0;
}
#endif
