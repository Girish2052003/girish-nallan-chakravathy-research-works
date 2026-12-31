/* Verification harness for the unmodified point.c call sequence.
 * All bit, byte, comparison, selection and clear routines are real.
 * Three observers stand at the normalization, XOF and conversion edges. */
#include "../../field.c"
#include "../../shake.h"

#if PROFILE == 128
#define BITS 520
#elif PROFILE == 192
#define BITS 777
#elif PROFILE == 256
#define BITS 1030
#else
#error Production profile required
#endif
#define LEN ((BITS + 7) / 8)
#define TOP_WORD ((BITS - 1) / CH_W)
#define TOP_BIT ((BITS - 1) % CH_W)
#define OCTETS (CH_W / 8)

extern unsigned long nondet_word(void);
extern void __CPROVER_assert(int, const char *);

static ch_ctx ctx;
static ch_num coefficient, original, normalized, converted, result;
static unsigned char digest[LEN];
static unsigned stage, step;

static void observe_norm(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    unsigned i;
    __CPROVER_assert(stage == 0 && c == &ctx && a == &coefficient, "normalization arguments");
    for (i = 0; i < CH_LIMBS; ++i) {
        __CPROVER_assert(a->v[i] == original.v[i], "normalization input");
    }
    *r = normalized;
    stage = 1;
}

static void observe_shake(unsigned char *out, size_t n,
                          const unsigned char *in, size_t m)
{
    static const unsigned char domain[] = "Chord/pair/v1";
    unsigned i, j, position;
    unsigned long value;

    __CPROVER_assert(stage == 1, "digest call order");
    __CPROVER_assert(n == LEN && m == LEN + 18, "exact point widths");
#ifdef WRONG_LENGTH
    __CPROVER_assert(n == 97, "incorrect folded width");
#endif
    for (i = 0; i < sizeof domain; ++i) {
        __CPROVER_assert(in[i] == domain[i], "domain including NUL");
    }
    __CPROVER_assert(256U * in[14] + in[15] == PROFILE, "profile order");
    for (i = 0; i < CH_LIMBS; ++i) {
        value = normalized.v[i];
        for (j = 0; j < OCTETS; ++j) {
            position = i * OCTETS + j;
            if (position < LEN) {
                __CPROVER_assert(in[15 + LEN - position] == value % 256UL,
                                 "normalized byte at reverse index");
            }
            value /= 256UL;
        }
    }
    __CPROVER_assert(256U * in[16 + LEN] + in[17 + LEN] == step % 65536UL,
                     "low sixteen step bits in big endian order");
    for (i = 0; i < LEN; ++i) out[i] = digest[i];
    stage = 2;
}

static void observe_mont(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    unsigned char wanted[LEN];
    unsigned i, j, position, small;
    unsigned long value;
    __CPROVER_assert(stage == 2 && c == &ctx && r == &result && a == r, "conversion arguments");

    for (i = 0; i < LEN; ++i) wanted[i] = digest[i];
    wanted[0] = (unsigned char)(wanted[0] % (1U << ((BITS - 1) % 8)));
    small = (unsigned)(wanted[LEN - 1] < 2);
    for (i = 0; i + 1 < LEN; ++i) small &= (unsigned)(wanted[i] == 0);
    if (small) wanted[LEN - 1] = 2;
    for (i = 0; i < CH_LIMBS; ++i) {
        value = 0;
        for (j = OCTETS; j > 0; --j) {
            position = i * OCTETS + j - 1;
            value *= 256UL;
            if (position < LEN) value += wanted[LEN - 1 - position];
        }
        __CPROVER_assert(a->v[i] == value, "full decoded and selected limb");
    }
    *r = converted;
    stage = 3;
}

#define ch_norm observe_norm
#define ch_shake observe_shake
#define ch_mont observe_mont
#include "../../point.c"

void point_call(void)
{
    unsigned i;
    unsigned long high;
    stage = 0;
    ctx.profile = PROFILE;
    for (i = 0; i < TOP_WORD; ++i) ctx.p.v[i] = (ch_word)nondet_word();
    high = 1UL << TOP_BIT;
    ctx.p.v[TOP_WORD] = (ch_word)(high | (nondet_word() & (high - 1)));
    for (i = TOP_WORD + 1; i < CH_LIMBS; ++i) ctx.p.v[i] = 0;
    for (i = 0; i < CH_LIMBS; ++i) {
        coefficient.v[i] = (ch_word)nondet_word();
        normalized.v[i] = (ch_word)nondet_word();
        converted.v[i] = (ch_word)nondet_word();
    }
    original = coefficient;
    step = (unsigned)nondet_word();
    for (i = 0; i < LEN; ++i) digest[i] = (unsigned char)nondet_word();
    ch_param(&ctx, &result, &coefficient, step);
    __CPROVER_assert(stage == 3, "three observations");
    for (i = 0; i < CH_LIMBS; ++i) {
        __CPROVER_assert(result.v[i] == converted.v[i], "conversion output");
        __CPROVER_assert(coefficient.v[i] == original.v[i], "coefficient retained");
    }
}
