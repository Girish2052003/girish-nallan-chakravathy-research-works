/* Independent forward action comparisons, only for the test field p = 419.
 * Build with -DCH_TEST_TINY. All tapes and coefficients are public fixtures. */
#include "../internal.h"
#include "velu.h"
#include <stdio.h>
#include <stdlib.h>

#ifndef CH_TEST_TINY
#error CH_TEST_TINY required
#endif

#define VERIFY(test) do { if (!(test)) { \
    fprintf(stderr, "check_actions.c line %d failed\n", __LINE__); \
    exit(EXIT_FAILURE); } } while (0)

static unsigned index_of(unsigned x)
{
    unsigned i;
    for (i = 0; i < 27; ++i)
        if (affine[i][0] == x)
            return i;
    return 27;
}

/* This oracle follows the affine transition table in the fixed order 3,5,7.
 * Its answers do not depend on the projective arithmetic or a batch plan. */
static unsigned expected(unsigned idx, const signed char *e)
{
    unsigned i, j;
    int a, col;
    for (i = 0; i < 3; ++i) {
        a = e[i];
        col = 1 + 2 * (int)i + (a < 0);
        for (j = 0; j < (unsigned)abs(a); ++j) {
            idx = index_of(affine[idx][col]);
            VERIFY(idx < 27);
        }
    }
    return affine[idx][0];
}

int main(void)
{
    ch_ctx ctx;
    ch_num input, result, want, coefficient;
    signed char e[3];
    unsigned a, i, j, tape, out;
    unsigned long count;
    VERIFY(ch_init(&ctx, 0) && ctx.n == 3 && ctx.words == 1);
    VERIFY(ctx.p.v[0] == 419 && ctx.primes[0] == 3 &&
           ctx.primes[1] == 5 && ctx.primes[2] == 7);
    for (a = 0; a < 419; ++a) {
        ch_set(&coefficient, a);
        ch_mont(&ctx, &input, &coefficient);
        VERIFY(ch_valid(&ctx, &input) == (index_of(a) < 27));
    }
    printf("F_419 membership: 419/419 agree, %u-bit limbs\n", (unsigned)CH_W);
    count = 0;
    for (i = 0; i < 27; ++i) {
        a = affine[i][0];
        ch_set(&coefficient, a);
        ch_mont(&ctx, &input, &coefficient);
        for (tape = 0; tape < 4096; ++tape) {
            for (j = 0; j < 3; ++j)
                e[j] = (signed char)((int)((tape >> (8 - 4*j)) & 15U) - 8);
            out = expected(i, e);
            /* The actual API uses an in-place action. */
            result = input;
            if (!ch_act(&ctx, &result, &result, e)) {
                fprintf(stderr, "Unfinished at coefficient %u tape %u\n", a, tape);
                return EXIT_FAILURE;
            }
            ch_set(&want, out);
            ch_norm(&ctx, &result, &result);
            for (j = 0; j < CH_LIMBS; ++j)
                VERIFY(result.v[j] == want.v[j]);
            ++count;
        }
        printf("Coefficient %u: all 4096 actions completed and agreed\n", a);
        fflush(stdout);
    }
    VERIFY(count == 27UL * 4096UL);
    printf("%lu/%lu actions agreed with affine Velu sums\n", count, 27UL * 4096UL);
    return EXIT_SUCCESS;
}
