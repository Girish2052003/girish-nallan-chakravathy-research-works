/* C90 exhaustive arithmetic test for p=419 only. Build with field.c
 * and -DCH_TEST_TINY. All reference expressions fit unsigned long. */
#include "../internal.h"
#include <stdio.h>
#include <stdlib.h>

#ifndef CH_TEST_TINY
#error CH_TEST_TINY required
#endif
#define P 419UL
#define CHECK(condition) do { if (!(condition)) { \
    fprintf(stderr, "check_tiny_field.c line %d failed\n", __LINE__); \
    exit(EXIT_FAILURE); } } while (0)

static unsigned long inverse(unsigned long a)
{
    unsigned long k;
    if (a == 0) return 0;
    for (k = 1; k < P; ++k)
        if ((k*a) % P == 1) return k;
    exit(EXIT_FAILURE);
}

static int character(unsigned long a)
{
    unsigned long k;
    if (a == 0) return 0;
    for (k = 1; k < P; ++k)
        if ((k*k) % P == a) return 1;
    return -1;
}

static void expect(const ch_num *r, unsigned long x)
{
    unsigned i;
    CHECK(r->v[0] == x);
    for (i = 1; i < CH_LIMBS; ++i) CHECK(r->v[i] == 0);
}

typedef void (*binary)(const ch_ctx *, ch_num *, const ch_num *, const ch_num *);

static void check_binary(const ch_ctx *c, binary op, const ch_num *a,
                         const ch_num *b, unsigned long result)
{
    ch_num t;
    op(c, &t, a, b);
    expect(&t, result);
    t = *a;
    op(c, &t, &t, b);
    expect(&t, result);
    t = *b;
    op(c, &t, a, &t);
    expect(&t, result);
}

int main(void)
{
    ch_ctx ctx;
    ch_num a, b, t;
    unsigned long x, y, radix, inv, ordinary, pairs;
    CHECK(ch_init(&ctx, 0) && ctx.words == 1);
    expect(&ctx.p, P);
    radix = (1UL << CH_W) % P;
    inv = inverse(radix);
    expect(&ctx.one, radix);
    expect(&ctx.rr, (radix*radix) % P);
    pairs = 0;
    for (x = 0; x < P; ++x) {
        ch_set(&a, (unsigned)x);
        expect(&a, x);
        ordinary = (x*inv) % P;
        t = a;
        ch_norm(&ctx, &t, &t);
        expect(&t, ordinary);
        t = a;
        ch_mont(&ctx, &t, &t);
        expect(&t, (x*radix) % P);
        t = a;
        ch_half(&ctx, &t, &t);
        expect(&t, (x*210UL) % P);
        t = a;
        ch_sqr(&ctx, &t, &t);
        expect(&t, (x*x*inv) % P);
        t = a;
        CHECK(ch_inv(&ctx, &t, &t) == (x != 0));
        expect(&t, (inverse(ordinary)*radix) % P);
        CHECK(ch_leg(&ctx, &a) == character(ordinary));
        for (y = 0; y < P; ++y) {
            ch_set(&b, (unsigned)y);
            expect(&b, y);
            check_binary(&ctx, ch_add, &a, &b, (x+y) % P);
            check_binary(&ctx, ch_sub, &a, &b, (x+P-y) % P);
            check_binary(&ctx, ch_mul, &a, &b, (x*y*inv) % P);
            ++pairs;
        }
    }
    CHECK(pairs == P*P);
    printf("F_419, %u-bit limbs: all %lu residues passed conversion, ", (unsigned)CH_W, P);
    puts("halving, squaring, inversion and character checks");
    printf("All %lu pairs passed addition, subtraction and Montgomery multiplication\n", pairs);
    puts("Each binary operation checked with separate, left and right output aliasing");
    return EXIT_SUCCESS;
}
