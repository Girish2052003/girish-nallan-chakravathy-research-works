/* SG-DIFRA Chord KEM v1. Bounded C90 research build.
 * See ../README.md for reconstruction history and unproved obligations. */
#include "internal.h"
#include "shake.h"
#include <string.h>

typedef struct { ch_num x, y; } pair;

static void output(unsigned char *dst, size_t n, size_t expected)
{
    if (dst && n == expected) ch_clear(dst, n);
}

static void pick(unsigned char *dst, const unsigned char *src, size_t n,
                 unsigned bit)
{
    volatile unsigned long mask;
    size_t i;
    mask = 0UL - (unsigned long)(bit & 1U);
    for (i = 0; i < n; ++i)
        dst[i] ^= (unsigned char)((dst[i] ^ src[i]) & mask);
}

static void keep(unsigned char *dst, size_t n, unsigned bit)
{
    volatile unsigned long mask;
    size_t i;
    mask = 0UL - (unsigned long)(bit & 1U);
    for (i = 0; i < n; ++i) dst[i] &= (unsigned char)mask;
}

/* Return the borrow of a fixed-width, big-endian byte subtraction. */
static unsigned below(const unsigned char *a, const unsigned char *b, size_t n)
{
    unsigned v;
    v = 0;
    while (n != 0) {
        --n;
        v = (((unsigned)a[n] - (unsigned)b[n] - v) >> 8) & 1U;
    }
    return v;
}

/* Multiply a byte accumulator by B and append the digit v. Width is
 * public. Schoolbook products 255*255 + 255 + 255 fit in 16 bits. */
static void append(const ch_ctx *c, unsigned char *acc, size_t n,
                   const ch_num *v)
{
    unsigned char b[CH_PK_MAX], out[CH_CT_MAX];
    size_t i, j, m;
    unsigned t, carry;
    m = c->sizes.pk_bytes;
    ch_write(b, m, &c->half);
    memset(out, 0, n);
    ch_write(out + n - m, m, v);
    for (i = 0; i < n; ++i) {
        carry = 0;
        for (j = 0; j < m && i+j < n; ++j) {
            t = (unsigned)acc[n-1-i] * b[m-1-j] + out[n-1-i-j] + carry;
            out[n-1-i-j] = (unsigned char)t;
            carry = t >> 8;
        }
        while (i+j < n) {
            t = out[n-1-i-j] + carry;
            out[n-1-i-j] = (unsigned char)t;
            carry = t >> 8;
            ++j;
        }
    }
    memcpy(acc, out, n);
    ch_clear(out, sizeof out);
}

/* In-place quotient by B, with one conditional subtraction per bit.
 * The remainder before each shift is in [0,B). */
static void pop(const ch_ctx *c, unsigned char *a, size_t n, ch_num *v)
{
    ch_num t, u;
    unsigned bit, ge, q, j;
    size_t i;
    ch_set(v, 0);
    for (i = 0; i < n; ++i) {
        q = 0;
        for (j = 8; j != 0; --j) {
            bit = ((unsigned)a[i] >> (j-1)) & 1U;
            ch_iadd(&t, v, v);
            t.v[0] |= (ch_word)bit;
            ge = 1U - ch_lt(&t, &c->half);
            ch_isub(&u, &t, &c->half);
            ch_select(&t, &u, ge);
            *v = t;
            q = 2U*q + ge;
        }
        a[i] = (unsigned char)q;
    }
    ch_clear(&t, sizeof t);
    ch_clear(&u, sizeof u);
}

static void message(const ch_ctx *c, unsigned char *out, const pair *m)
{
    size_t n;
    n = c->sizes.m_bytes;
    memset(out, 0, n);
    ch_write(out + n - c->sizes.pk_bytes, c->sizes.pk_bytes, &m->x);
    append(c, out, n, &m->y);
}

static void exponents(const ch_ctx *c, signed char *e, const unsigned char *a,
                      size_t n, unsigned offset)
{
    unsigned i, j, k, v;
    for (i = 0; i < c->n; ++i) {
        v = 0;
        for (j = 0; j < 4; ++j) {
            k = offset + 4*(c->n - 1 - i) + j;
            v |= (((unsigned)a[n-1-k/8] >> (k%8)) & 1U) << j;
        }
        e[i] = (signed char)((int)v - 8);
    }
}

/* Normalized field value to canonical digit. */
static void fold(const ch_ctx *c, ch_num *a)
{
    ch_num t;
    ch_norm(c, a, a);
    ch_isub(&t, &c->p, a);
    ch_select(a, &t, ch_lt(&t, a));
    ch_clear(&t, sizeof t);
}

static int base_action(const ch_ctx *c, ch_num *u, const signed char *e)
{
    int ok;
    ch_set(u, 0);
    ok = ch_act(c, u, u, e);
    fold(c, u);
    return ok;
}

static void translate(const ch_ctx *c, ch_num *v, const ch_num *pad, int undo)
{
    ch_num t, u;
    unsigned bit;
    if (undo) {
        bit = ch_lt(v, pad);
        ch_iadd(&t, v, &c->half);
        ch_select(v, &t, bit);
        ch_isub(&u, v, pad);
    } else {
        ch_iadd(&u, v, pad);
        ch_isub(&t, &u, &c->half);
        ch_select(&u, &t, 1U - ch_lt(&u, &c->half));
    }
    *v = u;
    ch_clear(&t, sizeof t);
    ch_clear(&u, sizeof u);
}

static int apply_pad(const ch_ctx *c, pair *body, const ch_num *peer,
                     const signed char *e, int sender)
{
    struct { ch_num zero, a, b, u, v, t; } w;
    int ok;
    ch_set(&w.zero, 0);
    ch_mont(c, &w.a, peer);
    ch_sub(c, &w.b, &w.zero, &w.a);
    ok = ch_act(c, &w.u, &w.a, e);
    ok &= ch_act(c, &w.v, &w.b, e);
    if (sender) ch_sub(c, &w.v, &w.zero, &w.v);
    ch_add(c, &w.t, &w.u, &w.v);
    ch_half(c, &w.t, &w.t);
    fold(c, &w.t);
    translate(c, &body->x, &w.t, !sender);
    ch_sub(c, &w.t, &w.u, &w.v);
    ch_half(c, &w.t, &w.t);
    fold(c, &w.t);
    translate(c, &body->y, &w.t, !sender);
    ch_clear(&w, sizeof w);
    return ok;
}

static void hash(const ch_ctx *c, unsigned char *out, size_t n, unsigned tag,
                 const unsigned char *pk, const unsigned char *m)
{
    /* ASCII SG-DIFRA/R18/Chord/v1 followed by a zero byte. */
    static const unsigned char prefix[] = {
        83,71,45,68,73,70,82,65,47,82,49,56,47,67,104,111,114,100,47,118,49,0
    };
    unsigned char frame[sizeof prefix + 3 + CH_PK_MAX + CH_M_MAX];
    size_t off;
    memcpy(frame, prefix, sizeof prefix);
    off = sizeof prefix;
    frame[off++] = (unsigned char)(c->profile >> 8);
    frame[off++] = (unsigned char)c->profile;
    frame[off++] = (unsigned char)tag;
    memcpy(frame + off, pk, c->sizes.pk_bytes);
    off += c->sizes.pk_bytes;
    memcpy(frame + off, m, c->sizes.m_bytes);
    ch_shake(out, n, frame, off + c->sizes.m_bytes);
    ch_clear(frame, sizeof frame);
}

static int encrypt(const ch_ctx *c, unsigned char *ct, unsigned char *key,
                   const unsigned char *pk, const ch_num *u, const pair *m)
{
    struct {
        unsigned char raw[CH_G_MAX], msg[CH_M_MAX];
        signed char e[CH_MAX_N];
        ch_num v;
        pair body;
    } w;
    size_t len, salt, glen;
    int ok;
    len = c->sizes.ct_bytes;
    glen = (4*c->n + c->salt_bits + 7)/8;
    salt = (c->salt_bits + 7)/8;
    message(c, w.msg, m);
    hash(c, w.raw, glen, 71, pk, w.msg);
    exponents(c, w.e, w.raw, glen, c->salt_bits);
    ok = base_action(c, &w.v, w.e);
    w.body = *m;
    ok &= apply_pad(c, &w.body, u, w.e, 1);
    memset(ct, 0, len);
    memcpy(ct + len - salt, w.raw + glen - salt, salt);
    ct[len-salt] &= (unsigned char)(255U >> (8*salt - c->salt_bits));
    append(c, ct, len, &w.v);
    append(c, ct, len, &w.body.x);
    append(c, ct, len, &w.body.y);
    hash(c, key, CH_KEY_BYTES, 72, pk, w.msg);
    ch_clear(&w, sizeof w);
    return ok;
}

/* Select the first eligible tape. An arithmetic failure before a choice
 * is terminal. Later dummy computations cannot replace a choice. */
int ch_keygen(unsigned profile, unsigned char *pk, size_t pk_len,
              unsigned char *sk, size_t sk_len, ch_rng rng, void *state)
{
    ch_ctx c;
    struct {
        unsigned char raw[CH_SK_MAX], encoded[CH_PK_MAX];
        signed char e[CH_MAX_N];
        ch_num u;
    } w;
    unsigned i, found, complete, take, ok;
    if (!ch_init(&c, profile)) return CH_INVALID;
    output(pk, pk_len, c.sizes.pk_bytes);
    output(sk, sk_len, c.sizes.sk_bytes);
    if (!pk || !sk || !rng || pk_len != c.sizes.pk_bytes ||
        sk_len != c.sizes.sk_bytes) return CH_INVALID;
    found = 0;
    complete = 1;
    for (i = 0; i < 2; ++i) {
        if (!rng(state, w.raw, sk_len)) {
            ch_clear(&w, sizeof w);
            ch_clear(pk, pk_len);
            ch_clear(sk, sk_len);
            return CH_RANDOM;
        }
        if (c.n & 1U) w.raw[0] &= 15U;
        exponents(&c, w.e, w.raw, sk_len, 0);
        ok = (unsigned)base_action(&c, &w.u, w.e);
        complete &= found | ok;
        take = (1U-found) & ok & (1U-(unsigned)ch_zero(&w.u));
        ch_write(w.encoded, pk_len, &w.u);
        pick(pk, w.encoded, pk_len, take);
        pick(sk, w.raw, sk_len, take);
        found |= take;
    }
    keep(pk, pk_len, complete & found);
    keep(sk, sk_len, complete & found);
    ch_clear(&w, sizeof w);
    return CH_INTERNAL * (int)(1U-complete) +
           CH_RETRY * (int)(complete & (1U-found));
}

static int draw_message(const ch_ctx *c, pair *m, ch_rng rng, void *state)
{
    unsigned char bound[CH_M_MAX], a[CH_M_MAX], chosen[CH_M_MAX];
    unsigned i, mask, found, valid;
    size_t n;
    n = c->sizes.m_bytes;
    memset(bound, 0, n);
    ch_write(bound + n - c->sizes.pk_bytes, c->sizes.pk_bytes, &c->half);
    ch_set(&m->x, 0);
    append(c, bound, n, &m->x);
    mask = 255U;
    while ((mask >> 1) >= bound[0] && mask) mask >>= 1;
    memset(chosen, 0, n);
    found = 0;
    for (i = 0; i < 256; ++i) {
        if (!rng(state, a, n)) {
            ch_clear(a, sizeof a);
            ch_clear(chosen, sizeof chosen);
            return CH_RANDOM;
        }
        a[0] &= (unsigned char)mask;
        valid = below(a, bound, n);
        pick(chosen, a, n, valid & (1U-found));
        found |= valid;
    }
    pop(c, chosen, n, &m->y);
    ch_read(&m->x, chosen + n - c->sizes.pk_bytes, c->sizes.pk_bytes);
    ch_clear(chosen, sizeof chosen);
    ch_clear(a, sizeof a);
    return (int)found;
}

int ch_encaps(unsigned profile, unsigned char *ct, size_t ct_len,
              unsigned char *key, size_t key_len,
              const unsigned char *pk, size_t pk_len, ch_rng rng, void *state)
{
    ch_ctx c;
    ch_num u, t;
    pair m;
    int found, ok;
    if (!ch_init(&c, profile)) return CH_INVALID;
    output(ct, ct_len, c.sizes.ct_bytes);
    output(key, key_len, CH_KEY_BYTES);
    if (!ct || !key || !pk || !rng || ct_len != c.sizes.ct_bytes ||
        key_len != CH_KEY_BYTES || pk_len != c.sizes.pk_bytes) return CH_INVALID;
    ch_read(&u, pk, pk_len);
    if (ch_zero(&u) || ch_cmp(&u, &c.half) >= 0) return CH_INVALID;
    ch_mont(&c, &t, &u);
    if (!ch_valid(&c, &t)) return CH_INVALID;
    found = draw_message(&c, &m, rng, state);
    if (found == CH_RANDOM) {
        ch_clear(&m, sizeof m);
        return CH_RANDOM;
    }
    ok = encrypt(&c, ct, key, pk, &u, &m);
    keep(ct, ct_len, (unsigned)(ok & found));
    keep(key, key_len, (unsigned)(ok & found));
    ch_clear(&m, sizeof m);
    return CH_RETRY*(1-found) + CH_INTERNAL*found*(1-ok);
}

/* Parse all three digits. After the divisions the remainder of the
 * byte accumulator is the salt, bounded by 2^salt_bits. */
static int unpack(const ch_ctx *c, const unsigned char *ct, ch_num *v, pair *body)
{
    unsigned char tmp[CH_CT_MAX];
    size_t len, i, start;
    unsigned bad;
    ch_num t;
    len = c->sizes.ct_bytes;
    memcpy(tmp, ct, len);
    pop(c, tmp, len, &body->y);
    pop(c, tmp, len, &body->x);
    pop(c, tmp, len, v);
    start = len - (c->salt_bits+7)/8;
    bad = 0;
    for (i = 0; i < start; ++i) bad |= tmp[i];
    if (c->salt_bits % 8) bad |= tmp[start] >> (c->salt_bits % 8);
    if (bad) return 0;
    ch_mont(c, &t, v);
    return ch_valid(c, &t);
}

int ch_decaps(unsigned profile, unsigned char *key, size_t key_len,
              const unsigned char *ct, size_t ct_len,
              const unsigned char *sk, size_t sk_len)
{
    ch_ctx c;
    struct {
        unsigned char pk[CH_PK_MAX], check[CH_CT_MAX];
        signed char e[CH_MAX_N];
        ch_num u, v;
        pair m;
    } w;
    unsigned ok, invalid, diff, match;
    size_t i;
    if (!ch_init(&c, profile)) return CH_INVALID;
    output(key, key_len, CH_KEY_BYTES);
    if (!key || !ct || !sk || key_len != CH_KEY_BYTES ||
        sk_len != c.sizes.sk_bytes) return CH_INVALID;
    if (ct_len != c.sizes.ct_bytes || !unpack(&c, ct, &w.v, &w.m))
        return CH_REJECT;
    invalid = (c.n & 1U) & (unsigned)((sk[0] & 240U) != 0);
    exponents(&c, w.e, sk, sk_len, 0);
    ok = (unsigned)base_action(&c, &w.u, w.e);
    invalid |= ok & (unsigned)ch_zero(&w.u);
    ch_write(w.pk, c.sizes.pk_bytes, &w.u);
    ok &= (unsigned)apply_pad(&c, &w.m, &w.v, w.e, 0);
    ok &= (unsigned)encrypt(&c, w.check, key, w.pk, &w.u, &w.m);
    diff = 0;
    for (i = 0; i < ct_len; ++i)
        diff |= (unsigned)(ct[i] ^ w.check[i]);
    match = (unsigned)(diff == 0);
    keep(key, key_len, (1U-invalid) & ok & match);
    ch_clear(&w, sizeof w);
    return CH_INVALID * (int)invalid + (int)(1U-invalid) *
        (CH_INTERNAL * (int)(1U-ok) + CH_REJECT * (int)(ok & (1U-match)));
}
