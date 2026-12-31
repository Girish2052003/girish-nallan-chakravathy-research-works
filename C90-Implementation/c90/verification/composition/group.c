/* Frama-C Eva. Arbitrary initialized field outputs with frame checks. */
#include <__fc_builtin.h>
#include <string.h>
#include "../../internal.h"
#define ANY(x) Frama_C_make_unknown((char *)&(x),sizeof (x))
#define COIN Frama_C_interval(0,1)

static void read_num(const ch_num *a)
{
    /*@ assert \valid_read(a) && \initialized(a); */
}
static void write_num(ch_num *a)
{
    ANY(*a);
}

static void unary(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    read_num(a);
    write_num(r);
}
static void binary(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    read_num(b);
    unary(c,r,a);
}
#define ch_add binary
#define ch_sub binary
#define ch_mul binary
#define ch_half unary
#define ch_sqr unary

void ch_clear(void *dst, size_t n) { memset(dst,0,n); }
void ch_set(ch_num *a, unsigned x) { write_num(a); }
void ch_scale(ch_num *a, unsigned x) { read_num(a); write_num(a); }
unsigned ch_div(ch_num *a, unsigned x)
{
    /*@ assert 3 <= x <= 911; */
    read_num(a);
    write_num(a);
    return 0;
}
int ch_zero(const ch_num *a) { read_num(a); return COIN; }
int ch_at(const ch_num *a, unsigned i) { read_num(a); return COIN; }
unsigned ch_bits(const ch_num *a)
{
    read_num(a);
    return Frama_C_unsigned_int_interval(0, CH_LIMBS * CH_W);
}
int ch_inv(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    unary(c,r,a);
    return COIN;
}
void ch_select(ch_num *a, const ch_num *b, unsigned bit)
{
    read_num(a);
    read_num(b);
    write_num(a);
}
int ch_leg(const ch_ctx *c, const ch_num *a)
{
    read_num(a);
    return Frama_C_interval(-1,2);
}
void ch_param(const ch_ctx *c, ch_num *r, const ch_num *a, unsigned step)
{
    unary(c,r,a);
}
int ch_cmp(const ch_num *a, const ch_num *b)
{
    read_num(a);
    read_num(b);
    return Frama_C_interval(-1,1);
}
unsigned ch_lt(const ch_num *a, const ch_num *b)
{
    read_num(a);
    read_num(b);
    return COIN;
}
int ch_bound(const ch_ctx *c, const ch_num *a)
{
    read_num(a);
    return COIN;
}

#include "action-graph.c"
#undef multiple
#undef collect

/*@ requires \initialized(p) && \initialized(k) && \initialized(f);
    requires \valid(out);
    assigns *out, \result \from *c, *p, *k, *f;
    ensures 0 <= \result <= 1;
    ensures \result == 1 ==> \initialized(out);
 */
static int multiple(const ch_ctx *c, point *out, const point *p,
                    const ch_num *k, const curve *f);

/*@ requires 3 <= ell <= 911;
    requires \initialized(f) && \initialized(p + (0 .. 1)) && \initialized(k);
    requires \valid(f) && \valid(p + (0 .. 1)) && \valid(rem) && \initialized(rem);
    assigns *f, p[0 .. 1], *rem \from *c, *f, *k, p[0 .. 1], *rem, ell;
 */
static void slot(const ch_ctx *c, curve *f, point p[2], const ch_num *k,
                 unsigned ell, signed char *rem);

/*@ requires 3 <= ell <= 911;
    requires \initialized(f) && \initialized(p + (0 .. 1)) && \initialized(kernel);
    requires \valid(f) && \valid(p + (0 .. 1));
    assigns *f, p[0 .. 1] \from *c, *f, *kernel, p[0 .. 1], ell;
 */
static void quotient(const ch_ctx *c, curve *f, unsigned ell,
                     const point *kernel, point p[2]);

static ch_ctx ctx;
static ch_num a, k;
static point pair[2], kernel;
static curve f;
static signed char ex[CH_MAX_N];

static void setup(void)
{
    ANY(ctx);
    ANY(a);
    ANY(k);
    ANY(pair);
    ANY(kernel);
    ANY(f);
    ANY(ex);
}
void ladder(void)
{
    point dst;
    int r;
    setup();
    r = multiple(&ctx,&dst,pair,&k,&f);
    if (r) {
        /*@ assert \initialized(&dst); */
        kernel = dst;
    }
    (void)multiple(&ctx,&kernel,&kernel,&k,&f);
}
void images(void)
{
    setup();
    quotient(&ctx,&f,Frama_C_unsigned_int_interval(3,911),&kernel,pair);
}
void candidate(void)
{
    setup();
    slot(&ctx,&f,pair,&k,Frama_C_unsigned_int_interval(3,911),ex);
}
void schedule(void)
{
    unsigned i;
    int ok;
    ch_num out;
    setup();
    ctx.n = COUNT;
    for (i = 0; i < COUNT; ++i)
        ctx.primes[i] = Frama_C_unsigned_int_interval(3,911);
    ok = ch_act(&ctx,&out,&a,ex);
    /*@ assert 0 <= ok <= 1 && \initialized(&out); */
}

/*@ requires 1 <= count <= COUNT;
    requires \initialized(f) && \initialized(p) && \initialized(bound);
    requires \valid_read(indices + (0 .. count-1));
    requires \valid(seen + (0 .. COUNT-1)) && \initialized(seen + (0 .. COUNT-1));
    requires \valid(bound);
    assigns *bound, seen[0 .. COUNT-1], \result \from *c, *f, *p, indices[0 .. count-1], count, seen[0 .. COUNT-1], *bound;
    ensures -1 <= \result <= 1;
    ensures \initialized(bound) && \initialized(seen + (0 .. COUNT-1));
 */
static int collect(const ch_ctx *c, const curve *f, const point *p,
                   const unsigned *indices, unsigned count,
                   unsigned char *seen, ch_num *bound);

void validation(void)
{
    int ok;
    setup();
    ctx.n = COUNT;
    ok = ch_valid(&ctx,&a);
    /*@ assert 0 <= ok <= 1; */
}
void subtree(void)
{
    unsigned indices[COUNT], n, i;
    unsigned char seen[COUNT];
    int result;
    setup();
    ANY(seen);
    ctx.n = COUNT;
    for (i = 0; i < COUNT; ++i)
        indices[i] = Frama_C_unsigned_int_interval(0,COUNT-1);
    n = Frama_C_unsigned_int_interval(1,COUNT);
    /*@ split n; */
    result = collect(&ctx,&f,&kernel,indices,n,seen,&k);
    /*@ assert -1 <= result <= 1; */
}
