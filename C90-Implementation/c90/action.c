/* SG-DIFRA Chord v1. Public validation and bounded, masked private action.
 * All field values, including projective (X:Z), are in Montgomery form.
 * Cofactors and products of degrees are ordinary positive integers. */
#include "internal.h"

#define BATCH 24

typedef struct {
    ch_num x, z;
} point;

/* a24 = (A + 2)/4 = n/d. Keep the ratio projective between quotients. */
typedef struct {
    ch_num n, d;
} curve;

static void start_curve(const ch_ctx *c, curve *f, const ch_num *a)
{
    ch_add(c, &f->n, a, &c->two);
    ch_half(c, &f->n, &f->n);
    ch_half(c, &f->n, &f->n);
    f->d = c->one;
}

static int finish_curve(const ch_ctx *c, ch_num *a, const curve *f)
{
    ch_num t;

    int ok;
    ok = ch_inv(c, &t, &f->d);
    ch_mul(c, &t, &t, &f->n);
    ch_add(c, &t, &t, &t);
    ch_add(c, &t, &t, &t);
    ch_sub(c, a, &t, &c->two);
    return ok;
}

/* Return x(2P), with both coordinates scaled by d. */
static void twice(const ch_ctx *c, point *out, const point *p, const curve *f)
{
    ch_num u, v, delta, t;

    ch_add(c, &u, &p->x, &p->z);
    ch_sub(c, &v, &p->x, &p->z);
    ch_sqr(c, &u, &u);
    ch_sqr(c, &v, &v);
    ch_sub(c, &delta, &u, &v);
    ch_mul(c, &v, &v, &f->d);
    ch_mul(c, &out->x, &u, &v);
    ch_mul(c, &t, &delta, &f->n);
    ch_add(c, &t, &t, &v);
    ch_mul(c, &out->z, &delta, &t);
}

/* x(P+Q) given x(P-Q) finite and nonzero. */
static void differential(const ch_ctx *c, point *out, const point *p,
                         const point *q, const point *diff)
{
    ch_num u, v, t;

    ch_add(c, &u, &p->x, &p->z);
    ch_sub(c, &t, &q->x, &q->z);
    ch_mul(c, &u, &u, &t);
    ch_sub(c, &v, &p->x, &p->z);
    ch_add(c, &t, &q->x, &q->z);
    ch_mul(c, &v, &v, &t);
    ch_add(c, &t, &u, &v);
    ch_sub(c, &v, &u, &v);
    ch_sqr(c, &t, &t);
    ch_sqr(c, &v, &v);
    ch_mul(c, &out->x, &diff->z, &t);
    ch_mul(c, &out->z, &diff->x, &v);
}

/* Consecutive multiples indexed by each scalar prefix. The caller may use
 * the same point for out and p. The point at infinity requires Z=0, X!=0. */
static int multiple(const ch_ctx *c, point *out, const point *p,
                    const ch_num *k, const curve *f)
{
    point left, right, sum;
    unsigned bits;

    bits = ch_bits(k);
    if (bits == 0) return 0;
    left = *p;
    twice(c, &right, p, f);
    while (--bits != 0) {
        differential(c, &sum, &left, &right, p);
        if (ch_at(k, bits - 1)) {
            twice(c, &right, &right, f);
            left = sum;
        } else {
            twice(c, &left, &left, f);
            right = sum;
        }
    }
    /* Restore exceptional inputs without branching on their coordinates. */
    sum = *p;
    if (!ch_at(k, 0)) {
        sum.x = c->one;
        ch_set(&sum.z, 0);
    }
    ch_select(&left.x, &sum.x, (unsigned)ch_zero(&p->x));
    ch_select(&left.z, &sum.z, (unsigned)ch_zero(&p->x));
    ch_select(&left.x, &p->x, (unsigned)ch_zero(&p->z));
    ch_select(&left.z, &p->z, (unsigned)ch_zero(&p->z));
    *out = left;
    return 1 - (ch_zero(&left.z) & ch_zero(&left.x));
}

/* base^ell * product^8 for positive ell. */
static void ratio_term(const ch_ctx *c, ch_num *out, const ch_num *base,
                       unsigned ell, const ch_num *product)
{
    ch_num pow, t;

    ch_sqr(c, &t, product);
    ch_sqr(c, &t, &t);
    ch_sqr(c, &t, &t);
    pow = *base;
    while (ell != 0) {
        if (ell & 1U) ch_mul(c, &t, &t, &pow);
        ell >>= 1;
        if (ell != 0) ch_sqr(c, &pow, &pow);
    }
    *out = t;
}

/* Evaluate one degree on both carriers. Only public degrees control
 * this loop. With a dummy kernel the polynomial output is discarded. */
static void quotient(const ch_ctx *c, curve *f, unsigned ell,
                     const point *kernel, point p[2])
{
    point prev, cur, next;
    ch_num minus, plus, num[2], den[2], u[2], v[2], m, n, h, k, t;
    unsigned i, j, last;

    minus = plus = c->one;
    for (j = 0; j < 2; ++j) {
        num[j] = den[j] = c->one;
        ch_add(c, &u[j], &p[j].x, &p[j].z);
        ch_sub(c, &v[j], &p[j].x, &p[j].z);
    }
    prev = cur = *kernel;
    last = (ell - 1) / 2;
    for (i = 1; i <= last; ++i) {
        ch_sub(c, &m, &cur.x, &cur.z);
        ch_add(c, &n, &cur.x, &cur.z);
        ch_mul(c, &minus, &minus, &m);
        ch_mul(c, &plus, &plus, &n);
        for (j = 0; j < 2; ++j) {
            ch_mul(c, &h, &u[j], &m);
            ch_mul(c, &k, &v[j], &n);
            ch_add(c, &t, &h, &k);
            ch_mul(c, &num[j], &num[j], &t);
            ch_sub(c, &t, &h, &k);
            ch_mul(c, &den[j], &den[j], &t);
        }
        if (i < last) {
            if (i == 1) twice(c, &next, kernel, f);
            else differential(c, &next, &cur, kernel, &prev);
            prev = cur;
            cur = next;
        }
    }
    ch_sub(c, &t, &f->n, &f->d);
    ratio_term(c, &m, &t, ell, &minus);
    ratio_term(c, &n, &f->n, ell, &plus);
    ch_sub(c, &f->d, &n, &m);
    f->n = n;
    for (j = 0; j < 2; ++j) {
        ch_sqr(c, &num[j], &num[j]);
        ch_sqr(c, &den[j], &den[j]);
        ch_mul(c, &p[j].x, &p[j].x, &num[j]);
        ch_mul(c, &p[j].z, &p[j].z, &den[j]);
    }
}

/* Two opposite signs without a search. For nonzero A use x=A/(r^2-1)
 * and y=-A-x=-r^2*x. The quadratic factor in the Montgomery RHS is
 * unchanged, and -1 is a nonsquare. */
static void carriers(const ch_ctx *c, point p[2], const ch_num *a, unsigned step)
{
    ch_num r, t, u, v, zero;
    unsigned base, swap;
    point tmp;
    ch_param(c, &r, a, step);
    base = (unsigned)ch_zero(a);
    ch_set(&zero, 0);
    p[0].x = *a;
    ch_sqr(c, &p[0].z, &r);
    ch_sub(c, &p[0].z, &p[0].z, &c->one);
    ch_select(&p[0].x, &r, base);
    ch_select(&p[0].z, &c->one, base);
    ch_mul(c, &u, a, &p[0].z);
    ch_add(c, &u, &u, &p[0].x);
    ch_sub(c, &p[1].x, &zero, &u);
    p[1].z = p[0].z;
    /* X Z (X^2 + A X Z + Z^2) = Z^4 f(X/Z). */
    ch_mul(c, &t, &u, &p[0].x);
    ch_sqr(c, &v, &p[0].z);
    ch_add(c, &t, &t, &v);
    ch_mul(c, &t, &t, &p[0].x);
    ch_mul(c, &t, &t, &p[0].z);
    swap = (unsigned)(1 - ch_leg(c, &t)) >> 1;
    tmp = p[0];
    ch_select(&p[0].x, &p[1].x, swap);
    ch_select(&p[1].x, &tmp.x, swap);
}

/* Both points are first stripped of the current degree. Their remaining
 * components are transported if and only if a real quotient was taken.
 * Every slot still evaluates the quotient. A missing component leaves
 * the exponent pending for a later round. */
static void slot(const ch_ctx *c, curve *f, point p[2], const ch_num *k,
                 unsigned ell, signed char *rem)
{
    point kernel, image[2];
    ch_num degree;
    curve candidate;
    unsigned neg, used, j;
    int e;

    e = *rem;
    neg = (unsigned)(((unsigned long)e >> 15) & 1UL);
    kernel = p[0];
    ch_select(&kernel.x, &p[1].x, neg);
    ch_select(&kernel.z, &p[1].z, neg);
    (void)multiple(c, &kernel, &kernel, k, f);
    ch_set(&degree, ell);
    for (j = 0; j < 2; ++j) {
        (void)multiple(c, &p[j], &p[j], &degree, f);
        image[j] = p[j];
    }
    candidate = *f;
    quotient(c, &candidate, ell, &kernel, image);
    used = (unsigned)(e != 0) & (unsigned)(1 - ch_zero(&kernel.z)) &
           (unsigned)(1 - ch_zero(&kernel.x)) & (unsigned)(1 - ch_zero(&candidate.d));
    ch_select(&f->n, &candidate.n, used);
    ch_select(&f->d, &candidate.d, used);
    for (j = 0; j < 2; ++j) {
        ch_select(&p[j].x, &image[j].x, used);
        ch_select(&p[j].z, &image[j].z, used);
    }
    *rem = (signed char)(e - (int)used * (1 - 2 * (int)neg));
}

/* The prefix length, cofactor ladder scalars, batch count, degrees and
 * step numbers depend only on public parameters. No success is assumed
 * for these particular finite budgets. Reject if a required step remains. */
#define ROUNDS 56
static unsigned prefix_count(unsigned n, unsigned round)
{
    unsigned cap;
    cap = round < 18 ? CH_MAX_N : round < 24 ? 24 : round < 32 ? 6 : 1;
    return n < cap ? n : cap;
}

int ch_act(const ch_ctx *c, ch_num *out, const ch_num *a, const signed char *e)
{
    struct {
        signed char rem[CH_MAX_N];
        ch_num current;
        point p[2];
        curve f;
    } w;
    ch_num k, cof, zero;
    unsigned i, j, start, end, stop, round, step, ok;
    if (c->n == 0 || c->n > CH_MAX_N) return 0;
    for (i = 0; i < c->n; ++i) w.rem[i] = e[i];
    w.current = *a;
    ok = ch_lt(a, &c->p);
    step = 0;
    for (round = 0; round < ROUNDS; ++round) {
        stop = prefix_count(c->n, round);
        for (start = 0; start < stop; start += BATCH) {
            end = start + BATCH;
            if (end > stop) end = stop;
            carriers(c, w.p, &w.current, step++);
            start_curve(c, &w.f, &w.current);
            ch_set(&k, 1);
            cof = c->order;
            for (i = start; i < end; ++i) {
                ch_scale(&k, c->primes[i]);
                (void)ch_div(&cof, c->primes[i]);
            }
            for (j = 0; j < 2; ++j)
                (void)multiple(c, &w.p[j], &w.p[j], &cof, &w.f);
            for (i = start; i < end; ++i) {
                (void)ch_div(&k, c->primes[i]);
                slot(c, &w.f, w.p, &k, c->primes[i], &w.rem[i]);
            }
            ok &= (unsigned)finish_curve(c, &w.current, &w.f);
        }
    }
    for (i = 0; i < c->n; ++i) ok &= (unsigned)(w.rem[i] == 0);
    ch_set(&zero, 0);
    ch_select(&w.current, &zero, 1U - ok);
    *out = w.current;
    ch_clear(&w, sizeof w);
    return (int)ok;
}

/* At each child apply the product of the opposite half. At a nonzero
 * leaf all other prime factors have been removed from the point order.
 * Result -1 = invalid, 0 = need more divisors, 1 = D^2 > 4p. */
static int collect(const ch_ctx *c, const curve *f, const point *p,
                   const unsigned *indices, unsigned count,
                   unsigned char *seen, ch_num *bound)
{
    unsigned i, mid;
    int result;
    ch_num k;
    point child;

    if (ch_zero(&p->z)) return 0;
    if (count == 1) {
        i = indices[0];
        if (seen[i] || ch_zero(&p->x)) return -1;
        seen[i] = 1;
        ch_scale(bound, c->primes[i]);
        return ch_bound(c, bound) ? 1 : 0;
    }
    mid = count / 2;
    ch_set(&k, 1);
    for (i = 0; i < mid; ++i) ch_scale(&k, c->primes[indices[i]]);
    if (!multiple(c, &child, p, &k, f)) return -1;
    result = collect(c, f, &child, indices + mid, count - mid, seen, bound);
    if (result != 0) return result;
    ch_set(&k, 1);
    for (i = mid; i < count; ++i) ch_scale(&k, c->primes[indices[i]]);
    if (!multiple(c, &child, p, &k, f)) return -1;
    return collect(c, f, &child, indices, mid, seen, bound);
}

int ch_valid(const ch_ctx *c, const ch_num *a)
{
    unsigned char seen[CH_MAX_N];
    unsigned indices[CH_MAX_N], i, count;
    ch_num t, bound;
    point p, q;
    curve f;
    int result;

    if (!c->n || c->n > CH_MAX_N || ch_cmp(a, &c->p) >= 0) return 0;
    ch_sqr(c, &t, a);
    ch_sub(c, &t, &t, &c->two);
    ch_sub(c, &t, &t, &c->two);
    if (ch_leg(c, &t) != -1) return 0;
    start_curve(c, &f, a);
    for (i = 0; i < c->n; ++i) seen[i] = 0;
    ch_set(&bound, 1);
    p.x = c->two;
    p.z = c->one;
    /* Enumerate x=2,...,p-1. Every such abscissa belongs to the curve
     * or its twist. The two orders sum to 2(p+1), so a divisor of p+1
     * certified on either side divides both. Hasse then forces order
     * p+1 once the accumulated divisor exceeds 2 sqrt(p). */
    while (!ch_zero(&p.x)) {
        if (!multiple(c, &q, &p, &c->order, &f) || !ch_zero(&q.z))
            return 0;
        t = bound;
        ch_scale(&t, 4);
        if (!multiple(c, &q, &p, &t, &f)) return 0;
        count = 0;
        for (i = 0; i < c->n; ++i)
            if (!seen[i]) indices[count++] = i;
        if (!count) return 0;
        result = collect(c, &f, &q, indices, count, seen, &bound);
        if (result != 0) return result > 0;
        ch_add(c, &p.x, &p.x, &c->one);
    }
    return 0;
}
