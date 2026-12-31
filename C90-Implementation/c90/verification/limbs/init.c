/* Check the frozen ch_init prelude and the controls after the arithmetic
 * cutpoint. presets.inc is generated from the concrete Lean profile. */
#include <assert.h>
#include "field.c"
#include "low.inc"
#include "presets.inc"

static int prepare(ch_ctx *c, unsigned profile, ch_num *initial)
{
#include "prelude.inc"
    *initial = z;
    return 1;
}

static void same(const ch_num *a, const ch_num *b)
{
    unsigned i;
    for (i = 0; i < CH_LIMBS; ++i) assert(a->v[i] == b->v[i]);
}

static void check(const ch_ctx *c)
{
    unsigned i;
    assert(c->profile == PROFILE);
    assert(c->n == FACTORS);
    assert(c->salt_bits == SALT);
    assert(c->words == WORDS);
    assert(c->factor == FACTOR);
    for (i = 0; i < FACTORS; ++i) assert(c->primes[i] == primes[i]);
    same(&c->p, &modulus);
    same(&c->order, &order);
    same(&c->half, &half);
}

void prelude_case(void)
{
    ch_ctx c;
    ch_num z;
    const ch_num initial = {{1}};
    assert(CH_W == LIMB_BITS);
    assert(CH_LIMBS == CAPACITY);
    assert(prepare(&c, PROFILE, &z) == 1);
    check(&c);
    same(&z, &initial);
}

#ifndef NATIVE
extern ch_num nondet_num(void);

/* Alias patterns in both repeated doublings and the construction of
 * c->two are compared with addition on distinct copies. */
void doubles_case(void)
{
    ch_ctx c;
    ch_num a = nondet_num(), b, z, sum;
    c.words = WORDS;
    c.p = nondet_num();
    z = a;
    b = a;
    ch_add(&c, &sum, &a, &b);
    ch_add(&c, &c.two, &z, &z);
    same(&c.two, &sum);
    ch_add(&c, &z, &z, &z);
    same(&z, &sum);
}
#else
#include <stdio.h>

/* A control-only check of the exact last two loops. Tags record the
 * iteration at which each result was copied. */
static unsigned steps, extra;
static void observe(const ch_ctx *c, ch_num *out, const ch_num *a, const ch_num *b)
{
    assert(a == b);
    assert(a->v[0] == steps);
    if (out == a) {
        ++steps;
        out->v[0] = (ch_word)steps;
    } else {
        assert(out == &c->two && steps == WORDS*CH_W);
        ++extra;
        out->v[0] = (ch_word)steps;
    }
}

#define ch_add observe
static int controls(ch_ctx *c, ch_num z)
{
    unsigned i;
#include "doublings.inc"
}
#undef ch_add

int main(void)
{
    ch_ctx c;
    ch_num z;
    prelude_case();
    assert(ch_init(&c, PROFILE));
    check(&c);
    same(&c.one, &one);
    same(&c.two, &two);
    same(&c.rr, &rr);
    ch_set(&z, 0);
    assert(controls(&c, z));
    assert(steps == 2*WORDS*CH_W && extra == 1);
    assert(c.one.v[0] == WORDS*CH_W);
    assert(c.two.v[0] == WORDS*CH_W);
    assert(c.rr.v[0] == steps);
    printf("C90 profile %u, %u-bit limbs, %u repeated and %u extra doublings passed\n",
           (unsigned)PROFILE, (unsigned)CH_W, steps, extra);
    return 0;
}
#endif
