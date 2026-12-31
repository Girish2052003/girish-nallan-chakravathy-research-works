/* Verification only. Use with -I pointing at the C90 implementation. */
#include "internal.h"
#include "tape/tape.h"

#define UNIT_BYTES (CH_W / 8U)
#define CAPACITY (CH_LIMBS * UNIT_BYTES)

/* i counts bytes up from the least significant byte of the integer.
 * Limbs run low to high. Within one limb native byte order matters. */
static size_t index_of(size_t i, int big)
{
    size_t base, part;
    base = i / UNIT_BYTES * UNIT_BYTES;
    part = i % UNIT_BYTES;
    return base + (big ? UNIT_BYTES - 1U - part : part);
}

#ifdef BE_PROOF

extern unsigned char nondet_byte(void);
extern ch_word nondet_word(void);
extern unsigned nondet_profile(void);
extern void __CPROVER_assert(int, const char *);

static void target_case(void)
{
    unsigned long witness;
    const unsigned char *view;

    __CPROVER_assert(CHAR_BIT == 8 && sizeof(ch_word) == UNIT_BYTES, "limb width");
    __CPROVER_assert(sizeof(unsigned long) == 8 && sizeof(unsigned) == 4, "LP64 words");
    __CPROVER_assert(sizeof(void *) == 8 && sizeof(size_t) == 8, "LP64 pointers");
    __CPROVER_assert(CHAR_MIN == 0, "s390x plain char");
#ifdef CH_SMALL
    __CPROVER_assert(CH_W == 16 && CH_LIMBS == 65, "small layout");
#else
    __CPROVER_assert(CH_W == 32 && CH_LIMBS == 33, "wide layout");
#endif
    witness = 0x01020304UL;
    view = (const unsigned char *)&witness;
    __CPROVER_assert(view[4] == 1 && view[5] == 2 && view[6] == 3 && view[7] == 4,
                     "native big-endian bytes");
}

void sizes_case(void)
{
    unsigned t;
    size_t pk, sk, ct, msg;
    ch_sizes s;
    int status;
    target_case();
    t = nondet_profile();
    pk = sk = ct = msg = 0;
    if (t == 128 || t == 192 || t == 256) {
        pk = (size_t)t / 2 + 1;
        sk = 38 + 14 * ((t - 128) / 64);
        ct = 250 + 124 * ((t - 128) / 64);
        msg = pk * 2;
    }
#ifdef CH_TEST_TINY
    else if (!t) {
        pk = 1;
        sk = msg = 2;
        ct = 4;
    }
#endif
    __CPROVER_assert(ch_get_sizes(t, NULL) == CH_INVALID, "null sizes");
    status = ch_get_sizes(t, &s);
    __CPROVER_assert(status == (pk ? CH_OK : CH_INVALID), "sizes status");
    if (pk) {
        __CPROVER_assert(s.pk_bytes == pk && s.sk_bytes == sk, "key sizes");
        __CPROVER_assert(s.ct_bytes == ct && s.m_bytes == msg, "body sizes");
    }
    __CPROVER_assert(ch_tape_keygen_bytes(t) == 2 * sk, "key tape size");
    __CPROVER_assert(ch_tape_encaps_bytes(t) == 256 * msg, "message tape size");
}

void codec_case(void)
{
    unsigned char src[NBYTES + 2], dst[NBYTES + 2], digit;
    ch_num n;
    size_t i, len;
    const unsigned char *view;
    target_case();
    len = NBYTES;
    for (i = 0; i < len + 2; ++i) {
        src[i] = nondet_byte();
        dst[i] = 165;
    }
    ch_read(&n, src + 1, len);
    view = (const unsigned char *)&n.v;
    for (i = 0; i < CAPACITY; ++i) {
        digit = i < len ? src[len - i] : 0;
        __CPROVER_assert(view[index_of(i, 1)] == digit, "physical digit");
    }
    ch_write(dst + 1, len, &n);
    __CPROVER_assert(dst[0] == 165 && dst[len + 1] == 165, "output guards");
    for (i = 0; i < len; ++i) {
        digit = i < CAPACITY ? src[len - i] : 0;
        __CPROVER_assert(dst[len - i] == digit, "encoded byte");
    }

    /* Exercise arbitrary high limbs too, independent of the decoding step. */
    for (i = 0; i < CH_LIMBS; ++i)
        n.v[i] = nondet_word();
    for (i = 0; i < len; ++i)
        dst[i + 1] = nondet_byte();
    ch_write(dst + 1, len, &n);
    __CPROVER_assert(dst[0] == 165 && dst[len + 1] == 165, "writer guards");
    for (i = 0; i < len; ++i) {
        digit = i < CAPACITY ? view[index_of(i, 1)] : 0;
        __CPROVER_assert(dst[len - i] == digit, "independent writer");
    }
}
#else
#include "shake.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void check(int ok, const char *why)
{
    if (!ok) {
        fprintf(stderr, "check failed: %s\n", why);
        exit(EXIT_FAILURE);
    }
}

static void emit(const unsigned char *p, size_t n)
{
    check(fwrite(p, 1, n, stdout) == n, "transcript write");
}

static void integer(unsigned long x)
{
    unsigned char b[4];
    check(x <= 4294967295UL, "integer record");
    b[0] = (unsigned char)(x >> 24);
    b[1] = (unsigned char)(x >> 16);
    b[2] = (unsigned char)(x >> 8);
    b[3] = (unsigned char)x;
    emit(b, 4);
}

static int empty(const unsigned char *p, size_t n)
{
    size_t i;
    for (i = 0; i < n; ++i)
        if (p[i]) return 0;
    return 1;
}

static unsigned char pattern(unsigned i, unsigned seed)
{
    return (unsigned char)(73U * i + ((i * i) >> 3) + 19U + seed);
}

static void check_layout(void)
{
    unsigned long witness;
    const unsigned char *p;
    witness = 0x01020304UL;
    p = (const unsigned char *)&witness;
    check(CHAR_BIT == 8 && sizeof(ch_word) == UNIT_BYTES, "limb width");
    check(sizeof(unsigned long) == 8 && sizeof(unsigned) == 4, "LP64 words");
    check(sizeof(void *) == 8 && sizeof(size_t) == 8, "LP64 pointers");
    if (EXPECT_BIG) {
        check(p[4] == 1 && p[5] == 2 && p[6] == 3 && p[7] == 4, "big endian");
        check(CHAR_MIN == 0, "s390x plain char");
    } else {
        check(p[0] == 4 && p[1] == 3 && p[2] == 2 && p[3] == 1, "little endian");
    }
#ifdef CH_SMALL
    check(CH_W == 16 && CH_LIMBS == 65, "small layout");
#else
    check(CH_W == 32 && CH_LIMBS == 33, "wide layout");
#endif
}

static void check_codec(void)
{
    unsigned char src[CH_CT_MAX + 3], dst[CH_CT_MAX + 3], digit;
    size_t i, n, keep;
    ch_num x;
    const unsigned char *view;
    for (n = 0; n <= CH_CT_MAX + 1U; ++n) {
        for (i = 0; i < n; ++i) src[i + 1] = pattern((unsigned)i, (unsigned)n);
        memset(dst, 165, sizeof dst);
        ch_read(&x, src + 1, n);
        view = (const unsigned char *)&x.v;
        for (i = 0; i < CAPACITY; ++i) {
            digit = i < n ? src[n - i] : 0;
            check(view[index_of(i, EXPECT_BIG)] == digit, "physical digit");
        }
        ch_write(dst + 1, n, &x);
        check(dst[0] == 165 && dst[n + 1] == 165, "output guards");
        for (i = 0; i < n; ++i) {
            digit = i < CAPACITY ? src[n - i] : 0;
            check(dst[n - i] == digit, "encoded byte");
        }
        /* The two capacities differ above 129 bytes. Compare the same
         * low bytes here after checking the entire buffer above. */
        keep = n > CH_PK_MAX ? CH_PK_MAX : n;
        emit(dst + 1 + n - keep, keep);
    }
}

static void check_sponge(void)
{
    static const unsigned lens[] = {0, 1, 31, 32, 64, 129, 135, 136, 137, 255, 272, 498};
    unsigned char in[CH_CT_MAX + 1], out[282];
    unsigned i, j;
    for (j = 0; j < CH_CT_MAX; ++j) in[1 + j] = pattern(j, 255);
    for (i = 0; i < sizeof lens / sizeof lens[0]; ++i) {
        memset(out, 165, sizeof out);
        ch_shake(out + 1, 280, in + 1, lens[i]);
        check(out[0] == 165 && out[281] == 165, "sponge guards");
        emit(out + 1, 280);
    }
}

static void write_field(const ch_ctx *c, const ch_num *x, unsigned len)
{
    ch_num plain;
    unsigned char buf[CH_PK_MAX];
    ch_norm(c, &plain, x);
    check(ch_lt(&plain, &c->p) == 1, "canonical field result");
    ch_write(buf, len, &plain);
    emit(buf, len);
}

static void check_field(unsigned t)
{
    static const unsigned steps[] = {0, 1, 255, 256, 335};
    ch_ctx c;
    ch_num p[3], r;
    unsigned char b[CH_PK_MAX];
    unsigned i, j, len;
    check(ch_init(&c, t), "context");
    len = (ch_bits(&c.p) + 7) / 8;
    check(len >= 2 && len <= sizeof b, "modulus size");
    integer(t);
    integer(c.n);
    integer(c.sizes.pk_bytes);
    integer(c.sizes.sk_bytes);
    integer(c.sizes.ct_bytes);
    integer(c.sizes.m_bytes);
    integer(ch_tape_keygen_bytes(t));
    integer(ch_tape_encaps_bytes(t));
    integer(len);
    ch_write(b, len, &c.p);
    emit(b, len);
    ch_set(&p[0], 0);
    ch_set(&r, 1);
    ch_isub(&p[1], &c.p, &r);
    b[0] = 0;
    for (i = 1; i < len; ++i) b[i] = pattern(i, t);
    b[len - 1] |= 1U;
    ch_read(&p[2], b, len);
    for (i = 0; i < 3; ++i) {
        check(ch_lt(&p[i], &c.p) == 1, "field input");
        ch_mont(&c, &p[i], &p[i]);
        write_field(&c, &p[i], len);
        for (j = 0; j < sizeof steps / sizeof steps[0]; ++j) {
            ch_param(&c, &r, &p[i], steps[j]);
            write_field(&c, &r, len);
        }
    }
    ch_add(&c, &r, &p[1], &p[2]);
    write_field(&c, &r, len);
    ch_sub(&c, &r, &p[2], &p[1]);
    write_field(&c, &r, len);
    ch_mul(&c, &r, &p[1], &p[2]);
    write_field(&c, &r, len);
    ch_sqr(&c, &r, &p[2]);
    write_field(&c, &r, len);
    ch_half(&c, &r, &p[2]);
    write_field(&c, &r, len);
    check(ch_inv(&c, &r, &p[2]), "inverse");
    write_field(&c, &r, len);
    check(!ch_inv(&c, &r, &p[0]) && ch_zero(&r), "zero inverse");
    check(ch_leg(&c, &p[0]) == 0 && ch_leg(&c, &p[1]) == -1, "character");
}

#ifdef CH_TEST_TINY
/* Compile the repository's existing test bridge into this translation unit.
 * It pulls in chord.c directly so the unmodified static codecs are exercised. */
#include "tests/codec.c"

struct vector {
    unsigned profile;
    const unsigned char *pk; size_t p;
    const unsigned char *sk; size_t s;
    const unsigned char *message; size_t m;
    const unsigned char *ct; size_t c;
    const unsigned char *key; size_t k;
};
#include "tests/vectors.h"

static void check_wire(const struct vector *v, unsigned n)
{
    static unsigned char pool[256UL * CH_M_MAX];
    unsigned char ct[CH_CT_MAX], s[CH_CT_MAX], digits[3 * CH_PK_MAX];
    unsigned char body[2 * CH_PK_MAX], msg[CH_M_MAX], tmp[CH_M_MAX];
    unsigned char plus[CH_PK_MAX], minus[CH_PK_MAX], back[CH_PK_MAX];
    unsigned char g[CH_G_MAX], h[CH_KEY_BYTES];
    signed char e[CH_MAX_N];
    unsigned salt, calls, i;
    size_t p, m, c, sn, gn;
    ch_num t, one;
    p = v->p;
    m = v->m;
    c = v->c;
    salt = v->profile ? 4 * v->profile + 1 - n : 8;
    check(configure(v->profile, p, v->s, c, m, n, salt), "wire dimensions");
    sn = (salt + 7) / 8;
    gn = (4 * n + salt + 7) / 8;
    check(c <= sizeof ct && p <= CH_PK_MAX && m <= CH_M_MAX && sn <= c &&
          gn <= sizeof g && n <= CH_MAX_N && n <= sizeof tmp &&
          v->k == sizeof h, "wire capacities");

    /* Archived ciphertext parsing and key framing, prior to re-encryption. */
    check(parsebytes(v->ct) == 1, "archived ciphertext parse");
    splitbytes(v->ct, s, digits, msg);
    packbytes(ct, s + c - sn, digits, digits + p);
    check(!memcmp(ct, v->ct, c), "archived ciphertext re-pack");
    framed(v->pk, v->message, g, h, e);
    check(!memcmp(h, v->key, v->k), "archived key frame");

    /* Exercise salt and digit boundaries with x = B - 1, y = 2,
     * and coefficient 2. That coefficient is singular. */
    ch_set(&one, 1);
    ch_isub(&t, &ctx.half, &one);
    ch_write(body, p, &t);
    memset(body + p, 0, p);
    body[2 * p - 1] = 2;
    memset(s, 255, sn);
    s[0] >>= sn * 8 - salt;
    packbytes(ct, s, body + p, body);
    emit(ct, c);
    check(!parsebytes(ct), "singular coefficient rejection");
    splitbytes(ct, s, digits, msg);
    emit(s, c);
    emit(digits, 3 * p);
    emit(msg, m);
    transforms(body, body + p, plus, minus, back);
    emit(plus, p);
    emit(minus, p);
    emit(back, p);
    ch_write(tmp, (ch_bits(&ctx.p) + 7) / 8, &ctx.half);
    folding(tmp, back);
    emit(back, p);
    framed(body, msg, g, h, e);
    emit(g, gn);
    emit(h, sizeof h);
    for (i = 0; i < n; ++i) {
        check(e[i] >= -8 && e[i] <= 7, "exponent range");
        tmp[i] = (unsigned char)(e[i] + 8);
    }
    emit(tmp, n);

    memset(pool, 255, 256 * m);
    check(samplebytes(pool, 0, &calls, tmp) == 0 && calls == 256, "exhaustion");
    memcpy(pool + 255 * m, msg, m);
    check(samplebytes(pool, 0, &calls, tmp) == 1 && calls == 256 &&
          !memcmp(tmp, msg, m), "last eligible message");
    check(samplebytes(pool, 256, &calls, tmp) == CH_RANDOM && calls == 256,
          "final entropy failure");
}

/* The tiny fixture is published test data. */
struct draw {
    unsigned char a, b;
    unsigned calls;
};
static int sample(void *arg, unsigned char *dst, size_t n)
{
    struct draw *d;
    d = (struct draw *)arg;
    if (n != 2) return 0;
    dst[0] = d->a;
    dst[1] = d->b;
    ++d->calls;
    return 1;
}

static void check_tiny(void)
{
    struct draw d;
    unsigned char pk[1], sk[2], ct[4], tx[32], rx[32], tape[512];
    ch_keypair a;
    ch_packet p;
    ch_shared k;
    d.a = 9;
    d.b = 136;
    d.calls = 0;
    check(ch_keygen(0, pk, 1, sk, 2, sample, &d) == CH_OK && d.calls == 2, "tiny key");
    d.a = 172;
    d.b = 66;
    d.calls = 0;
    check(ch_encaps(0, ct, 4, tx, 32, pk, 1, sample, &d) == CH_OK &&
          d.calls == 256, "tiny send");
    check(ch_decaps(0, rx, 32, ct, 4, sk, 2) == CH_OK, "tiny receive");
    check(!memcmp(rx, tx, 32), "tiny key agreement");
    emit(pk, 1);
    emit(sk, 2);
    emit(ct, 4);
    emit(tx, 32);
    emit(rx, 32);
    memset(tape, 136, 4);
    memcpy(tape + 2, sk, 2);
    check(ch_tape_keygen(0, &a, tape, 4) == 1 && empty(tape, 4), "tape key");
    memset(tape, 255, sizeof tape);
    tape[510] = d.a;
    tape[511] = d.b;
    check(ch_tape_encaps(0, &p, a.pk, 1, tape, sizeof tape) == 1 &&
          empty(tape, sizeof tape), "tape send");
    check(ch_checked_decaps(0, &k, p.ct, 4, a.sk, 2) == 1, "tape receive");
    check(!memcmp(a.pk, pk, 1) && !memcmp(a.sk, sk, 2) && !memcmp(p.ct, ct, 4) &&
          !memcmp(p.key, tx, 32) && !memcmp(k.key, rx, 32), "API bytes");
    emit(a.pk, 1);
    emit(a.sk, 2);
    emit(p.ct, 4);
    emit(p.key, 32);
    emit(k.key, 32);
    ct[3] ^= 1U;
    check(ch_decaps(0, rx, 32, ct, 4, sk, 2) == CH_REJECT &&
          empty(rx, sizeof rx), "original rejection");
    check(!ch_checked_decaps(0, &k, ct, 4, a.sk, 2) &&
          empty(k.key, sizeof k.key), "checked rejection");
}
#endif

int main(void)
{
    ch_sizes s;
    unsigned char buf[4];
    ch_keypair a;
    check_layout();
    check_codec();
    check_sponge();
    check_field(128);
    check_field(192);
    check_field(256);
    check(ch_get_sizes(17, &s) == CH_INVALID, "profile rejection");
    memset(buf, 165, sizeof buf);
    memset(&a, 165, sizeof a);
    check(!ch_tape_keygen(17, &a, buf, sizeof buf) &&
          empty(buf, sizeof buf) && empty((const unsigned char *)&a, sizeof a),
          "unsupported tape profile");
#ifdef CH_TEST_TINY
    check_field(0);
    check_tiny();
    {
        static const unsigned counts[] = {3, 75, 104, 131};
        unsigned i;
        check(sizeof examples / sizeof examples[0] == 4, "fixture count");
        for (i = 0; i < 4; ++i)
            check_wire(examples + i, counts[i]);
    }
#else
    check(ch_get_sizes(0, &s) == CH_INVALID && !ch_tape_keygen_bytes(0) &&
          !ch_tape_encaps_bytes(0), "production excludes tiny");
#endif
    check(!fflush(stdout), "flush");
    return EXIT_SUCCESS;
}
#endif
