#ifndef CHORD_INTERNAL_H
#define CHORD_INTERNAL_H
#include "chord.h"
#include <limits.h>
#if CHAR_BIT != 8
#error Chord v1 requires 8-bit bytes
#endif

/* Unsigned multiplication needs a double-width accumulator. The short
 * path also works where unsigned short has more than 16 value bits. */
#if !defined(CH_SMALL) && UINT_MAX == 4294967295UL && (ULONG_MAX / 4294967295UL > 4294967295UL)
typedef unsigned int ch_word;
#define CH_W 32
#define CH_MASK 4294967295UL
#else
typedef unsigned short ch_word;
#define CH_W 16
#define CH_MASK 65535UL
#endif
#define CH_LIMBS ((1030 + CH_W - 1) / CH_W)
#define CH_MAX_N 131

typedef struct { ch_word v[CH_LIMBS]; } ch_num;
typedef struct {
    unsigned n, primes[CH_MAX_N], words, profile, salt_bits;
    ch_sizes sizes;
    ch_num p, order, half;             /* ordinary unsigned integers */
    ch_num one, two, rr;               /* R, 2R, R^2 modulo p */
    ch_word factor;                    /* -1 / p modulo the word base */
} ch_ctx;

void ch_set(ch_num *a, unsigned x);
void ch_scale(ch_num *a, unsigned x);
unsigned ch_div(ch_num *a, unsigned x);
void ch_select(ch_num *dst, const ch_num *src, unsigned bit);
unsigned ch_lt(const ch_num *a, const ch_num *b);
int ch_cmp(const ch_num *a, const ch_num *b);
int ch_zero(const ch_num *a);
unsigned ch_bits(const ch_num *a);
int ch_at(const ch_num *a, unsigned i);
int ch_bound(const ch_ctx *c, const ch_num *a);
void ch_read(ch_num *a, const unsigned char *in, size_t len);
void ch_write(unsigned char *out, size_t len, const ch_num *a);
void ch_iadd(ch_num *out, const ch_num *a, const ch_num *b);
void ch_isub(ch_num *out, const ch_num *a, const ch_num *b);
int ch_init(ch_ctx *c, unsigned profile);
void ch_add(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b);
void ch_sub(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b);
void ch_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b);
void ch_sqr(const ch_ctx *c, ch_num *r, const ch_num *a);
void ch_half(const ch_ctx *c, ch_num *r, const ch_num *a);
void ch_mont(const ch_ctx *c, ch_num *r, const ch_num *a);
void ch_norm(const ch_ctx *c, ch_num *r, const ch_num *a);
int ch_inv(const ch_ctx *c, ch_num *r, const ch_num *a);
int ch_leg(const ch_ctx *c, const ch_num *a);
void ch_param(const ch_ctx *c, ch_num *r, const ch_num *a, unsigned step);
int ch_act(const ch_ctx *c, ch_num *out, const ch_num *a, const signed char *e);
int ch_valid(const ch_ctx *c, const ch_num *a);
#endif
