/* CBMC checks of the ch_bound public validator. */
#include <assert.h>
#include "field.c"
#include "low.inc"
#define BITS (CH_LIMBS * CH_W)
typedef unsigned __CPROVER_bitvector[BITS] packed;
typedef unsigned __CPROVER_bitvector[2 * BITS] wide;
typedef struct { ch_word v[2 * CH_LIMBS]; } storage;
extern ch_num nondet_num(void);
extern storage nondet_storage(void);
extern unsigned nondet_unsigned(void);

static int finish(const ch_ctx *c, const ch_word *square)
{
    ch_num target;
    unsigned i;
#include "compare.inc"
}

/* The comparisons use every square bit. The right operand reflects the
 * finite capacity of ch_scale. Lean separately proves 4p fits. */
void finish_case(void)
{
    storage full = nondet_storage();
    ch_ctx ctx;
    packed p;
    wide s;
    ctx.p = nondet_num();
    assert(sizeof(s) == sizeof(full.v));
    assert(sizeof(p) == sizeof(ctx.p.v));
    memcpy(&s, full.v, sizeof s);
    memcpy(&p, ctx.p.v, sizeof p);
    assert(finish(&ctx, full.v) == (s > (wide)(packed)(p << 2)));
}

void validator_case(void)
{
    ch_num a = nondet_num();
    ch_ctx ctx;
    int result;
    ctx.p = nondet_num();
    result = ch_bound(&ctx, &a);
    assert(result == 0 || result == 1);
}

/* Check one full arbitrary-index row against an independent window.
 * No precondition on the previous digits. */
static void iteration(const ch_num *a, unsigned i, ch_word *square)
{
    unsigned j;
    unsigned long carry, z;
#include "square.inc"
}

void window_case(void)
{
    storage prior = nondet_storage(), after;
    ch_num input = nondet_num();
#ifdef ROW
    unsigned i = ROW, j;
#else
    unsigned i = nondet_unsigned(), j;
#endif
    unsigned long carry = 0, t;
#ifdef ROW
    assert(i < CH_LIMBS);
#else
    __CPROVER_assume(i < CH_LIMBS);
#endif
    after = prior;
    iteration(&input, i, after.v);
    for (j = 0; j < CH_LIMBS; ++j) {
        t = (unsigned long)input.v[i] * input.v[j] + prior.v[i+j] + carry;
        assert(after.v[i+j] == (ch_word)t);
        carry = t >> CH_W;
    }
    assert(after.v[i+CH_LIMBS] == (ch_word)carry);
    for (j = 0; j < 2*CH_LIMBS; ++j)
        if (j < i || j > i+CH_LIMBS) assert(after.v[j] == prior.v[j]);
}

