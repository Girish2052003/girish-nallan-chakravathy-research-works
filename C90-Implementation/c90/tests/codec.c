/* C90 test bridge to the actual static codec and sampler.
 * Only for check_codec.py. Public fixtures, exact sizes, no production API. */
#include "chord.c"

static ch_ctx ctx;

int configure(unsigned profile, size_t p, size_t s, size_t ct, size_t m,
              unsigned n, unsigned salt)
{
    return ch_init(&ctx, profile) && ctx.n == n && ctx.salt_bits == salt &&
           ctx.sizes.pk_bytes == p &&
           ctx.sizes.sk_bytes == s && ctx.sizes.ct_bytes == ct &&
           ctx.sizes.m_bytes == m;
}

void packbytes(unsigned char *out, const unsigned char *salt,
               const unsigned char *v, const unsigned char *m)
{
    size_t n, s, p;
    ch_num t;
    pair pairval;
    n = ctx.sizes.ct_bytes;
    s = (ctx.salt_bits + 7) / 8;
    p = ctx.sizes.pk_bytes;
    memset(out, 0, n);
    memcpy(out + n - s, salt, s);
    ch_read(&t, v, p);
    ch_read(&pairval.x, m, p);
    ch_read(&pairval.y, m+p, p);
    append(&ctx, out, n, &t);
    append(&ctx, out, n, &pairval.x);
    append(&ctx, out, n, &pairval.y);
}

void splitbytes(const unsigned char *in, unsigned char *quotient,
                unsigned char *digits, unsigned char *msg)
{
    size_t n, p;
    ch_num t;
    pair pairval;
    n = ctx.sizes.ct_bytes;
    p = ctx.sizes.pk_bytes;
    memcpy(quotient, in, n);
    pop(&ctx, quotient, n, &pairval.y);
    pop(&ctx, quotient, n, &pairval.x);
    pop(&ctx, quotient, n, &t);
    ch_write(digits, p, &t);
    ch_write(digits+p, p, &pairval.x);
    ch_write(digits+2*p, p, &pairval.y);
    message(&ctx, msg, &pairval);
}

/* Also run the complete ciphertext parser, including public validation. */
int parsebytes(const unsigned char *in)
{
    ch_num t;
    pair pairval;
    return unpack(&ctx, in, &t, &pairval);
}

void transforms(const unsigned char *v, const unsigned char *pad,
                unsigned char *plus, unsigned char *minus, unsigned char *back)
{
    size_t p;
    ch_num a, b, t;
    p = ctx.sizes.pk_bytes;
    ch_read(&a, v, p);
    ch_read(&b, pad, p);
    t = a;
    translate(&ctx, &t, &b, 0);
    ch_write(plus, p, &t);
    translate(&ctx, &t, &b, 1);
    ch_write(back, p, &t);
    translate(&ctx, &a, &b, 1);
    ch_write(minus, p, &a);
}

void folding(const unsigned char *in, unsigned char *out)
{
    ch_num a;
    ch_read(&a, in, (ch_bits(&ctx.p) + 7) / 8);
    ch_mont(&ctx, &a, &a);
    fold(&ctx, &a);
    ch_write(out, ctx.sizes.pk_bytes, &a);
}

void framed(const unsigned char *pk, const unsigned char *msg,
            unsigned char *g, unsigned char *h, signed char *e)
{
    size_t n;
    n = (4*ctx.n + ctx.salt_bits + 7)/8;
    hash(&ctx, g, n, 71, pk, msg);
    hash(&ctx, h, CH_KEY_BYTES, 72, pk, msg);
    exponents(&ctx, e, g, n, ctx.salt_bits);
}

struct source {
    const unsigned char *start;
    unsigned calls, fail;
};

static int next_draw(void *arg, unsigned char *out, size_t n)
{
    struct source *s;
    s = (struct source *)arg;
    if (s->calls >= 256 || n != ctx.sizes.m_bytes) return 0;
    ++s->calls;
    if (s->calls == s->fail) return 0;
    memcpy(out, s->start, n);
    s->start += n;
    return 1;
}

int samplebytes(const unsigned char *pool, unsigned fail, unsigned *calls,
                unsigned char *out)
{
    struct source source;
    int status;
    pair m;
    source.start = pool;
    source.calls = 0;
    source.fail = fail;
    status = draw_message(&ctx, &m, next_draw, &source);
    *calls = source.calls;
    if (status == 1) message(&ctx, out, &m);
    return status;
}
