/* CIOS cutpoint checks on the actual field.c statements. n and j range
 * over every legal index. Each frame check has an arbitrary observer k. */
#include "internal.h"
#include <assert.h>
#include "low.inc"

#ifdef NATIVE
#include <stdio.h>
static unsigned nonce = 17;
static unsigned nondet_unsigned(void)
{
    nonce = nonce*1103515245U + 12345U;
    return nonce;
}
static ch_num nondet_num(void)
{
    ch_num t;
    unsigned i;
    for (i = 0; i < CH_LIMBS; ++i)
        t.v[i] = LOW(nondet_unsigned());
    return t;
}
#else
extern unsigned nondet_unsigned(void);
extern ch_num nondet_num(void);
#endif

static unsigned index_in(unsigned lo, unsigned hi)
{
    unsigned v = nondet_unsigned();
#ifdef NATIVE
    return lo + v % (hi-lo);
#else
    __CPROVER_assume(lo <= v && v < hi);
    return v;
#endif
}

void base_case(void)
{
    ch_num source = nondet_num();
    const ch_num *a = &source;
    unsigned i = index_in(0, CH_LIMBS);
    unsigned long x, carry;
#include "base.inc"
    assert(x == source.v[i] && carry == 0);
}

void first_case(void)
{
    ch_num operand = nondet_num(), prior = nondet_num(), t;
    const ch_num *b = &operand;
    unsigned j = index_in(0, CH_LIMBS), k = index_in(0, CH_LIMBS);
    unsigned long x = LOW(nondet_unsigned());
    unsigned long in = LOW(nondet_unsigned()), carry, z;
    t = prior;
    carry = in;
#include "left.inc"
    assert(z == x*operand.v[j] + prior.v[j] + in);
    assert(t.v[j] == (ch_word)z && carry == z >> CH_W);
    assert(k == j || t.v[k] == prior.v[k]);
}

void middle_case(void)
{
    ch_num t = nondet_num();
    ch_ctx ctx;
    const ch_ctx *c = &ctx;
    unsigned long in = LOW(nondet_unsigned()), high, z, m, carry;
    ctx.p = nondet_num();
    ctx.factor = LOW(nondet_unsigned());
    carry = in;
#include "middle.inc"
    assert(high == in);
    assert(m == (ch_word)((unsigned long)t.v[0]*ctx.factor));
    assert(z == m*ctx.p.v[0] + t.v[0]);
    assert(carry == z >> CH_W);
}

void second_case(void)
{
    ch_num prior = nondet_num(), t;
    ch_ctx ctx;
    const ch_ctx *c = &ctx;
    unsigned j = index_in(1, CH_LIMBS), k = index_in(0, CH_LIMBS);
    unsigned long m = LOW(nondet_unsigned());
    unsigned long in = LOW(nondet_unsigned()), carry, z;
    ctx.p = nondet_num();
    t = prior;
    carry = in;
#include "right.inc"
    assert(z == m*ctx.p.v[j] + prior.v[j] + in);
    assert(t.v[j-1] == (ch_word)z && carry == z >> CH_W);
    assert(k == j-1 || t.v[k] == prior.v[k]);
}

void last_case(void)
{
    ch_num prior = nondet_num(), t;
    unsigned n = index_in(1, CH_LIMBS+1), k = index_in(0, CH_LIMBS);
    unsigned long high = LOW(nondet_unsigned());
    unsigned long carry = LOW(nondet_unsigned());
    t = prior;
#include "last.inc"
    assert(t.v[n-1] == (ch_word)(high + carry));
    assert(k == n-1 || t.v[k] == prior.v[k]);
}

#ifdef NATIVE
int main(void)
{
    unsigned i;
    for (i = 0; i < 8192; ++i) {
        base_case();
        first_case();
        middle_case();
        second_case();
        last_case();
    }
    printf("Five CIOS blocks passed 8192 fixtures on %u-bit limbs\n",
           (unsigned)CH_W);
    return 0;
}
#endif
