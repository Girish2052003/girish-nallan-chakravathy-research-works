/* C90 and CBMC checks of the routing, unsigned comparisons and full
 * arrays used by the ZMod model. The cutpoints are documented in README. */
#include <assert.h>
#include "field.c"
#ifdef NATIVE
#include <stdio.h>
static unsigned nonce = 7;

static unsigned nondet_unsigned(void)
{
    nonce = nonce*1664525U + 1013904223U;
    return nonce;
}
static ch_num nondet_num(void)
{
    ch_num r;
    unsigned i;
    for (i = 0; i < CH_LIMBS; ++i)
        r.v[i] = (ch_word)(nondet_unsigned() & CH_MASK);
    return r;
}
#else
extern unsigned nondet_unsigned(void);
extern ch_num nondet_num(void);
#endif

static void same(const ch_num *a, const ch_num *b)
{
    unsigned i;
    for (i = 0; i < CH_LIMBS; ++i) assert(a->v[i] == b->v[i]);
}

/* The bodies of ch_sqr, ch_mont and ch_norm. Verify which arguments reach
 * ch_mul, with a nondeterministic result supplied by the recording stub. */
static const ch_ctx *owner;
static const ch_num *input;
static ch_num *output;
static unsigned operation, calls;
static ch_num returned;

static void observe_product(const ch_ctx *c, ch_num *r,
                            const ch_num *a, const ch_num *b)
{
    const ch_num one = {{1}};
    assert(c == owner && r == output && a == input && calls == 0);
    if (operation == 0) assert(a == b);
    else if (operation == 1) assert(b == &owner->rr);
    else same(b, &one);
    *r = returned;
    ++calls;
}
#define ch_mul observe_product
#define ch_sqr routed_sqr
#define ch_mont routed_mont
#define ch_norm routed_norm
#include "wrappers.inc"
#undef ch_mul
#undef ch_sqr
#undef ch_mont
#undef ch_norm

void route_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b;
    ctx.rr = nondet_num();
    returned = nondet_num();
    owner = &ctx;
    input = &a;
    output = &a;
    operation = 0;
    calls = 0;
    routed_sqr(&ctx, &a, &a);
    assert(calls == 1);
    same(&a, &returned);
    operation = 1;
    calls = 0;
    output = &b;
    routed_mont(&ctx, &b, &a);
    assert(calls == 1);
    same(&b, &returned);
    operation = 2;
    calls = 0;
    output = &a;
    routed_norm(&ctx, &a, &a);
    assert(calls == 1);
    same(&a, &returned);
}

/* Fold: normalize by multiplication with ordinary one. Everything
 * following that multiplication is the real full-capacity integer code. */
#define ch_norm routed_norm
#include "fold.inc"
#undef ch_norm
#include "translate.inc"

void fold_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), t, expected, scratch;
    unsigned long borrow;
    ctx.p = nondet_num();
    returned = nondet_num();
    owner = &ctx;
    input = &a;
    output = &a;
    operation = 2;
    calls = 0;
    fold(&ctx, &a);
    assert(calls == 1);
    expected = returned;
    (void)sub_words(&t, &ctx.p, &returned, CH_LIMBS);
    borrow = sub_words(&scratch, &t, &returned, CH_LIMBS);
    select_words(&expected, &t, (unsigned)borrow, CH_LIMBS);
    same(&a, &expected);
}

void apply_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), pad = nondet_num(), t, expected;
    unsigned long borrow;
    ctx.half = nondet_num();
    (void)add_words(&expected, &a, &pad, CH_LIMBS);
    borrow = sub_words(&t, &expected, &ctx.half, CH_LIMBS);
    select_words(&expected, &t, 1U - (unsigned)borrow, CH_LIMBS);
    translate(&ctx, &a, &pad, 0);
    same(&a, &expected);
}

void undo_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), pad = nondet_num(), t, scratch, z, expected;
    unsigned long borrow;
    ctx.half = nondet_num();
    borrow = sub_words(&scratch, &a, &pad, CH_LIMBS);
    (void)add_words(&t, &a, &ctx.half, CH_LIMBS);
    z = a;
    select_words(&z, &t, (unsigned)borrow, CH_LIMBS);
    (void)sub_words(&expected, &z, &pad, CH_LIMBS);
    translate(&ctx, &a, &pad, 1);
    same(&a, &expected);
}

/* The original apply_pad body is checked against an explicit sequence
 * of calls. Pointer roles also track the lifetimes of its temporaries. */
#include "pair.inc"
enum stage {
    ENTER, NEGATE_PEER, FIRST_ACTION, SECOND_ACTION, NEGATE_SECOND,
    SUM, HALVE_SUM, FOLD_SUM, FIRST_TRANSLATION,
    DIFFERENCE, HALVE_DIFFERENCE, FOLD_DIFFERENCE, SECOND_TRANSLATION, DONE
};
static enum stage phase;
static const signed char *exponents;
static const ch_num *zero, *positive, *negative, *left, *right, *temporary;
static pair *message;
static int sending, ok1, ok2;

static void enter(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    assert(c == owner && phase == ENTER && a == input);
    positive = r;
    phase = NEGATE_PEER;
}

static void difference(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    assert(c == owner);
    if (phase == NEGATE_PEER) {
        const ch_num zeros = {{0}};
        assert(b == positive && r != positive);
        same(a, &zeros);
        zero = a;
        negative = r;
        phase = FIRST_ACTION;
    } else if (phase == NEGATE_SECOND) {
        assert(a == zero && b == right && r == right && sending);
        phase = SUM;
    } else {
        assert(phase == DIFFERENCE && a == left && b == right && r == temporary);
        phase = HALVE_DIFFERENCE;
    }
}

static int action(const ch_ctx *c, ch_num *r, const ch_num *a, const signed char *e)
{
    assert(c == owner && e == exponents);
    if (phase == FIRST_ACTION) {
        assert(a == positive);
        left = r;
        phase = SECOND_ACTION;
        return ok1;
    }
    assert(phase == SECOND_ACTION && a == negative && r != left);
    right = r;
    phase = sending ? NEGATE_SECOND : SUM;
    return ok2;
}

static void sum(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    assert(c == owner && phase == SUM && a == left && b == right);
    assert(r != left && r != right);
    temporary = r;
    phase = HALVE_SUM;
}

static void halve(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    assert(c == owner && r == temporary && a == temporary);
    assert(phase == HALVE_SUM || phase == HALVE_DIFFERENCE);
    phase = phase == HALVE_SUM ? FOLD_SUM : FOLD_DIFFERENCE;
}

static void canonicalize(const ch_ctx *c, ch_num *a)
{
    assert(c == owner && a == temporary);
    assert(phase == FOLD_SUM || phase == FOLD_DIFFERENCE);
    phase = phase == FOLD_SUM ? FIRST_TRANSLATION : SECOND_TRANSLATION;
}

static void transfer(const ch_ctx *c, ch_num *r, const ch_num *a, int undo)
{
    assert(c == owner && a == temporary && undo == !sending);
    if (phase == FIRST_TRANSLATION) {
        assert(r == &message->x);
        phase = DIFFERENCE;
    } else {
        assert(phase == SECOND_TRANSLATION && r == &message->y);
        phase = DONE;
    }
}

#define ch_mont enter
#define ch_sub difference
#define ch_act action
#define ch_add sum
#define ch_half halve
#define fold canonicalize
#define translate transfer
#include "apply.inc"
#undef ch_mont
#undef ch_sub
#undef ch_act
#undef ch_add
#undef ch_half
#undef fold
#undef translate

void path_case(void)
{
    ch_ctx ctx;
    ch_num pk;
    signed char e[CH_MAX_N];
    pair body;
    int result;
    phase = ENTER;
    owner = &ctx;
    input = &pk;
    exponents = e;
    message = &body;
    sending = (int)(nondet_unsigned() & 1U);
    ok1 = (int)(nondet_unsigned() & 1U);
    ok2 = (int)(nondet_unsigned() & 1U);
    result = apply_pad(&ctx, &body, &pk, e, sending);
    assert(phase == DONE);
    assert(result == (ok1 & ok2));
}

#ifdef NATIVE
int main(void)
{
    unsigned i;
    for (i = 0; i < 8192; ++i) {
        route_case();
        fold_case();
        apply_case();
        undo_case();
        path_case();
    }
    printf("8192 fixtures for five array/control checks on %u-bit limbs\n",
           (unsigned)CH_W);
    return 0;
}
#endif
