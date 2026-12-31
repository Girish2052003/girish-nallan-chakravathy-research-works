/* Verification only. The C bodies come from extract.py. Full arrays are
 * copied at call boundaries. 'lane' is arbitrary and fixed per execution. */
#include "../../internal.h"
#define DECLARATIONS
#include "calls.inc"
#undef DECLARATIONS

extern void __CPROVER_assert(int, const char *);
extern void __CPROVER_assume(int);
extern unsigned nondet_unsigned(void);
extern int nondet_int(void);
extern signed char nondet_exponent(void);
extern ch_num nondet_num(void);
extern point nondet_point(void);
extern curve nondet_curve(void);

#define REQUIRE(x) __CPROVER_assert((x), #x)
#define ASSUME(x) __CPROVER_assume(x)
#define VALUE(p) ((p)->v[lane])
#define SAME(x,y) (VALUE(x) == VALUE(y))
#define POINT(a,b) (SAME(&(a)->x, &(b)->x) && SAME(&(a)->z, &(b)->z))
#define CURVE_EQ(a,b) (SAME(&(a)->n, &(b)->n) && SAME(&(a)->d, &(b)->d))

static ch_ctx ctx;
#ifndef RATIO
static unsigned lane;
static void init(void)
{
    lane = nondet_unsigned();
    ASSUME(lane < CH_LIMBS);
    ctx.one = nondet_num();
    ctx.two = nondet_num();
}
#endif

#if defined(SLOT) || defined(LADDER) || defined(CARRIERS)
static int present(const ch_num *x)
{
    unsigned i;
    int nz;
    nz = 0;
    for (i = 0; i < CH_LIMBS; ++i)
        nz |= (x->v[i] != 0);
    return nz;
}
#endif

#if defined(SLOT) || defined(LADDER)
static int nondet_status(void)
{
    int result;
    result = nondet_int();
    ASSUME(result == 0 || result == 1);
    return result;
}
#endif

#ifdef SLOT
static point original[2], stripped[2], proposed[2], target;
static curve start, updated;
static unsigned ell, ladders, quotients;
static int pending;
static ch_num suffix;

static int multiple(const ch_ctx *c, point *out, const point *p,
                    const ch_num *k, const curve *f)
{
    unsigned j;
    REQUIRE(c == &ctx && out == p);
    REQUIRE(CURVE_EQ(f, &start));
    REQUIRE(ladders < 3 && quotients == 0);
    if (ladders == 0) {
        REQUIRE(POINT(p, &original[pending < 0]));
        REQUIRE(SAME(k, &suffix));
        *out = target;
    } else {
        j = ladders - 1;
        REQUIRE(POINT(p, &original[j]));
        REQUIRE(VALUE(k) == (lane == 0 ? ell : 0U));
        *out = stripped[j];
    }
    ++ladders;
    return nondet_status();
}

static void quotient(const ch_ctx *c, curve *f, unsigned q,
                     const point *kernel, point p[2])
{
    REQUIRE(c == &ctx && q == ell);
    REQUIRE(ladders == 3 && quotients == 0);
    REQUIRE(CURVE_EQ(f, &start));
    REQUIRE(POINT(kernel, &target));
    REQUIRE(POINT(&p[0], &stripped[0]));
    REQUIRE(POINT(&p[1], &stripped[1]));
    *f = updated;
    p[0] = proposed[0];
    p[1] = proposed[1];
    ++quotients;
}
#include "calls.inc"

void slot_case(void)
{
    curve f;
    point p[2];
    signed char rem;
    int use;
    init();
    ell = nondet_unsigned();
    ASSUME(ell >= 3 && ell <= 911);
    rem = nondet_exponent();
    pending = (int)rem;
    f = start = nondet_curve();
    p[0] = original[0] = nondet_point();
    p[1] = original[1] = nondet_point();
    suffix = nondet_num();
    stripped[0] = nondet_point();
    stripped[1] = nondet_point();
    proposed[0] = nondet_point();
    proposed[1] = nondet_point();
    updated = nondet_curve();
    target = nondet_point();
    use = pending != 0 && present(&target.x) && present(&target.z) && present(&updated.d);
    slot(&ctx, &f, p, &suffix, ell, &rem);
    REQUIRE(ladders == 3 && quotients == 1);
    REQUIRE(CURVE_EQ(&f, use ? &updated : &start));
    REQUIRE(POINT(&p[0], use ? &proposed[0] : &stripped[0]));
    REQUIRE(POINT(&p[1], use ? &proposed[1] : &stripped[1]));
    REQUIRE((int)rem == (use ? (pending < 0 ? pending+1 : pending-1) : pending));
}
#endif

#ifdef RATIO
/* Free commutative monomials. Coordinates count factors of base and
 * product. Bound each exponent before the simulated field operation. */
void ch_sqr(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    REQUIRE(c == &ctx);
    REQUIRE(a->v[0] <= 455 && a->v[1] <= 4);
    r->v[0] = (ch_word)(2U * a->v[0]);
    r->v[1] = (ch_word)(2U * a->v[1]);
}
void ch_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    REQUIRE(c == &ctx);
    REQUIRE((unsigned)a->v[0] <= 911 && (unsigned)b->v[0] <= 911);
    REQUIRE((unsigned)a->v[1] <= 8 && (unsigned)b->v[1] <= 8);
    r->v[0] = (ch_word)((unsigned)a->v[0] + (unsigned)b->v[0]);
    r->v[1] = (ch_word)((unsigned)a->v[1] + (unsigned)b->v[1]);
}
#include "calls.inc"

void ratio_case(void)
{
    ch_num base, product, out;
    unsigned q;
    q = nondet_unsigned();
    ASSUME(q > 0 && q <= 911);
    base = nondet_num();
    product = nondet_num();
    base.v[0] = product.v[1] = 1;
    base.v[1] = product.v[0] = 0;
    ratio_term(&ctx, &out, &base, q, &product);
    REQUIRE(out.v[0] == q && out.v[1] == 8);
}
#endif

#ifdef LADDER
static point base, initial, old_l, old_r, sum_result, dbl_result;
static curve start;
static ch_num exponent;
static unsigned bits, iteration, parity, digit, entries, exits, sums, doubles, parity_calls, digits;

unsigned ch_bits(const ch_num *a)
{
    REQUIRE(a == &exponent);
    return bits;
}

int ch_at(const ch_num *a, unsigned i)
{
    REQUIRE(a == &exponent);
    if (exits != 0) {
        REQUIRE(i == 0 && parity_calls == 0);
        ++parity_calls;
        return (int)parity;
    }
    REQUIRE(iteration > 1 && i == iteration-2 && digits == 0);
    ++digits;
    return (int)digit;
}

static void twice(const ch_ctx *c, point *out, const point *p, const curve *f)
{
    REQUIRE(c == &ctx && f == &start);
    if (entries == 0) {
        REQUIRE(doubles == 0 && out != p);
        REQUIRE(POINT(p, &base));
        *out = initial;
    } else {
        REQUIRE(doubles == 1 && sums == 1 && digits == 1 && out == p);
        REQUIRE(POINT(p, digit ? &old_r : &old_l));
        *out = dbl_result;
    }
    ++doubles;
}

static void differential(const ch_ctx *c, point *out, const point *p,
                         const point *q, const point *diff)
{
    REQUIRE(c == &ctx && p != q && out != p && out != q);
    REQUIRE(POINT(p, &old_l) && POINT(q, &old_r) && POINT(diff, &base));
    REQUIRE(entries == 1 && sums == 0 && digits == 0);
    *out = sum_result;
    ++sums;
}

/* The body is tested for every possible live state at the loop head,
 * including the last condition check (iteration = 1). */
static void enter_ladder(point *left, point *right, unsigned *n)
{
    REQUIRE(bits > 0 && *n == bits && doubles == 1 && entries == 0);
    REQUIRE(POINT(left, &base) && POINT(right, &initial));
    ++entries;
    *left = old_l;
    *right = old_r;
    *n = iteration;
}

static void leave_ladder(const point *left, const point *right)
{
    REQUIRE(entries == 1 && exits == 0 && parity_calls == 0);
    if (iteration == 1) {
        REQUIRE(POINT(left, &old_l) && POINT(right, &old_r));
        REQUIRE(doubles == 1 && sums == 0 && digits == 0);
    } else {
        REQUIRE(POINT(left, digit ? &sum_result : &dbl_result));
        REQUIRE(POINT(right, digit ? &dbl_result : &sum_result));
        REQUIRE(doubles == 2 && sums == 1 && digits == 1);
    }
    ++exits;
}
#include "calls.inc"

void ladder_case(void)
{
    point p, dest, expected, *out;
    int success;
    init();
    bits = nondet_unsigned();
    iteration = nondet_unsigned();
    parity = nondet_unsigned();
    digit = nondet_unsigned();
    ASSUME(bits <= 1056);
    ASSUME((bits == 0 && iteration == 0) ||
           (iteration >= 1 && iteration <= bits));
    ASSUME(parity <= 1 && digit <= 1);
    ASSUME(iteration != 2 || digit == parity);
    start = nondet_curve();
    exponent = nondet_num();
    p = base = nondet_point();
    dest = nondet_point();
    initial = nondet_point();
    old_l = nondet_point();
    old_r = nondet_point();
    sum_result = nondet_point();
    dbl_result = nondet_point();
    out = nondet_int() ? &p : &dest;
    expected = *out;
    success = multiple(&ctx, out, &p, &exponent, &start);
    if (bits == 0) {
        REQUIRE(success == 0 && !entries && !exits && !doubles && !sums);
        REQUIRE(POINT(out, &expected));
        return;
    }
    REQUIRE(entries == 1 && exits == 1 && parity_calls == 1);
    if (iteration == 1) expected = old_l;
    else if (digit) expected = sum_result;
    else expected = dbl_result;
    if (!present(&base.x)) {
        expected = base;
        if (!parity) {
            expected.x = ctx.one;
            ch_set(&expected.z, 0);
        }
    }
    if (!present(&base.z)) expected = base;
    REQUIRE(POINT(out, &expected));
    REQUIRE(success == (present(&expected.x) || present(&expected.z)));
}
#endif

#if defined(QUOTIENT) || defined(CARRIERS) || defined(CURVE) || defined(PAIR)
/* An independent trace specification. The helper's next whole-array
 * reply is unconstrained. Each invocation checks the operator and both
 * operand words before writing to its (possibly aliased) destination. */
enum operation { ADD, SUB, MUL, SQR, HALF, INV, TERM };
struct entry {
    enum operation op;
    ch_word l, r;
    ch_num result;
};
static struct entry logbook[32];
static unsigned written, cursor;
static ch_num expect(enum operation op, ch_num l, ch_num r)
{
    REQUIRE(written < 32);
    logbook[written].op = op;
    logbook[written].l = VALUE(&l);
    logbook[written].r = VALUE(&r);
    logbook[written].result = nondet_num();
    return logbook[written++].result;
}
static void reply(const ch_ctx *c, ch_num *out, const ch_num *l, const ch_num *r,
                  enum operation op)
{
    REQUIRE(c == &ctx);
    REQUIRE(cursor < written);
    REQUIRE(logbook[cursor].op == op);
    REQUIRE(logbook[cursor].l == VALUE(l));
    REQUIRE(logbook[cursor].r == VALUE(r));
    *out = logbook[cursor++].result;
}
void ch_add(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    reply(c, r, a, b, ADD);
}
void ch_sub(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    reply(c, r, a, b, SUB);
}
void ch_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    reply(c, r, a, b, MUL);
}
void ch_sqr(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    reply(c, r, a, a, SQR);
}
#endif

#ifdef PAIR
#include "calls.inc"

/* Both branches share the same operation oracle. The output may alias
 * the first input in twice. Every differential call uses a separate
 * output, as in multiple and quotient. */
void pair_case(void)
{
    point p, q, d, out, expected, *dst;
    curve f;
    ch_num u, v, t, delta;
    init();
    p = nondet_point();
    if (nondet_int()) {
        f = nondet_curve();
        u = expect(ADD, p.x, p.z);
        v = expect(SUB, p.x, p.z);
        u = expect(SQR, u, u);
        v = expect(SQR, v, v);
        delta = expect(SUB, u, v);
        v = expect(MUL, v, f.d);
        expected.x = expect(MUL, u, v);
        t = expect(MUL, delta, f.n);
        t = expect(ADD, t, v);
        expected.z = expect(MUL, delta, t);
        dst = nondet_int() ? &p : &out;
        twice(&ctx, dst, &p, &f);
        REQUIRE(cursor == 10 && written == cursor);
        REQUIRE(POINT(dst,&expected));
    } else {
        q = nondet_point();
        d = nondet_point();
        u = expect(ADD, p.x, p.z);
        t = expect(SUB, q.x, q.z);
        u = expect(MUL, u, t);
        v = expect(SUB, p.x, p.z);
        t = expect(ADD, q.x, q.z);
        v = expect(MUL, v, t);
        t = expect(ADD, u, v);
        v = expect(SUB, u, v);
        t = expect(SQR, t, t);
        v = expect(SQR, v, v);
        expected.x = expect(MUL, d.z, t);
        expected.z = expect(MUL, d.x, v);
        differential(&ctx, &out, &p, &q, &d);
        REQUIRE(cursor == 12 && written == cursor);
        REQUIRE(POINT(&out,&expected));
    }
}
#endif

#ifdef QUOTIENT
static point kernel, uv[2], old_prev, old_cur, next_point;
static curve start;
static ch_num minus0, plus0, numerator[2], denominator[2];
static unsigned iter, ell, ndbl, ndiff, entries, exits;

static unsigned enter(unsigned last, ch_num *minus, ch_num *plus,
                      ch_num num[2], ch_num den[2], const ch_num u[2],
                      const ch_num v[2], point *prev, point *cur)
{
    unsigned j;
    REQUIRE(last == ell / 2 && cursor == 4 && !entries);
    REQUIRE(SAME(minus,&ctx.one) && SAME(plus,&ctx.one));
    REQUIRE(POINT(prev,&kernel) && POINT(cur,&kernel));
    for (j = 0; j < 2; ++j) {
        REQUIRE(SAME(&num[j],&ctx.one) && SAME(&den[j],&ctx.one));
        REQUIRE(SAME(&u[j],&uv[j].x) && SAME(&v[j],&uv[j].z));
        num[j] = numerator[j];
        den[j] = denominator[j];
    }
    *minus = minus0;
    *plus = plus0;
    *prev = old_prev;
    *cur = old_cur;
    ++entries;
    return iter;
}
static void twice(const ch_ctx *c, point *out, const point *p, const curve *f)
{
    REQUIRE(c == &ctx && p == &kernel && CURVE_EQ(f,&start));
    REQUIRE(entries == 1 && !exits && cursor == 20);
    *out = next_point;
    ++ndbl;
}
static void differential(const ch_ctx *c, point *out, const point *p,
                         const point *q, const point *diff)
{
    REQUIRE(c == &ctx && q == &kernel);
    REQUIRE(POINT(p,&old_cur) && POINT(diff,&old_prev));
    REQUIRE(entries == 1 && !exits && cursor == 20);
    *out = next_point;
    ++ndiff;
}
static void leave(const point *prev, const point *cur)
{
    REQUIRE(cursor == 20 && entries == 1 && !exits);
    if (iter == ell / 2) {
        REQUIRE(!ndbl && !ndiff);
        REQUIRE(POINT(prev,&old_prev) && POINT(cur,&old_cur));
    } else {
        REQUIRE(ndbl == (unsigned)(iter == 1));
        REQUIRE(ndiff == (unsigned)(iter != 1));
        REQUIRE(POINT(prev,&old_cur) && POINT(cur,&next_point));
    }
    ++exits;
}
static void ratio_term(const ch_ctx *c, ch_num *out, const ch_num *base,
                       unsigned q, const ch_num *product)
{
    REQUIRE(q == ell);
    reply(c, out, base, product, TERM);
}
#include "calls.inc"

void quotient_case(void)
{
    unsigned j;
    curve f, result;
    point p[2], image[2];
    ch_num m, n, minus, plus, h, k, t, num[2], den[2];
    init();
    ell = nondet_unsigned();
    iter = nondet_unsigned();
    ASSUME(ell >= 3 && ell <= 911 && ell % 2 == 1);
    ASSUME(iter >= 1 && iter <= ell/2);
    f = start = nondet_curve();
    kernel = nondet_point();
    next_point = nondet_point();
    old_prev = nondet_point();
    old_cur = nondet_point();
    minus0 = nondet_num();
    plus0 = nondet_num();
    for (j = 0; j < 2; ++j) {
        numerator[j] = nondet_num();
        denominator[j] = nondet_num();
        p[j] = nondet_point();
        uv[j].x = expect(ADD, p[j].x, p[j].z);
        uv[j].z = expect(SUB, p[j].x, p[j].z);
    }
    m = expect(SUB, old_cur.x, old_cur.z);
    n = expect(ADD, old_cur.x, old_cur.z);
    minus = expect(MUL, minus0, m);
    plus = expect(MUL, plus0, n);
    for (j = 0; j < 2; ++j) {
        h = expect(MUL, uv[j].x, m);
        k = expect(MUL, uv[j].z, n);
        t = expect(ADD, h, k);
        num[j] = expect(MUL, numerator[j], t);
        t = expect(SUB, h, k);
        den[j] = expect(MUL, denominator[j], t);
    }
    t = expect(SUB, start.n, start.d);
    m = expect(TERM, t, minus);
    result.n = expect(TERM, start.n, plus);
    result.d = expect(SUB, result.n, m);
    for (j = 0; j < 2; ++j) {
        m = expect(SQR, num[j], num[j]);
        n = expect(SQR, den[j], den[j]);
        image[j].x = expect(MUL, p[j].x, m);
        image[j].z = expect(MUL, p[j].z, n);
    }
    quotient(&ctx, &f, ell, &kernel, p);
    REQUIRE(cursor == 32 && written == 32 && exits == 1);
    REQUIRE(CURVE_EQ(&f,&result));
    REQUIRE(POINT(&p[0],&image[0]) && POINT(&p[1],&image[1]));
}
#endif

#ifdef CARRIERS
static ch_num a0, r0, test;
static unsigned batch_number, param_calls, legendre_calls;
static int character;
void ch_param(const ch_ctx *c, ch_num *r, const ch_num *a, unsigned step)
{
    REQUIRE(!param_calls && !cursor && c == &ctx && a == &a0);
    REQUIRE(step == batch_number);
    *r = r0;
    ++param_calls;
}
int ch_leg(const ch_ctx *c, const ch_num *t)
{
    REQUIRE(param_calls == 1 && cursor == 10 && !legendre_calls);
    REQUIRE(c == &ctx && SAME(t, &test));
    ++legendre_calls;
    return character;
}
#include "calls.inc"

void carriers_case(void)
{
    ch_num sq, z0, z, x, u, y, t, v, zero;
    point p[2];
    init();
    a0 = nondet_num();
    r0 = nondet_num();
    batch_number = nondet_unsigned();
    character = nondet_int();
    ASSUME(character >= -1 && character <= 1);
    ch_set(&zero, 0);
    sq = expect(SQR, r0, r0);
    z0 = expect(SUB, sq, ctx.one);
    x = present(&a0) ? a0 : r0;
    z = present(&a0) ? z0 : ctx.one;
    u = expect(MUL, a0, z);
    u = expect(ADD, u, x);
    y = expect(SUB, zero, u);
    t = expect(MUL, u, x);
    v = expect(SQR, z, z);
    t = expect(ADD, t, v);
    t = expect(MUL, t, x);
    test = expect(MUL, t, z);
    carriers(&ctx, p, &a0, batch_number);
    REQUIRE(param_calls == 1 && legendre_calls == 1 && cursor == written);
    REQUIRE(SAME(&p[0].x, character == -1 ? &y : &x));
    REQUIRE(SAME(&p[1].x, character == -1 ? &x : &y));
    REQUIRE(SAME(&p[0].z,&z) && SAME(&p[1].z,&z));
}
#endif

#ifdef CURVE
static int inverse_status;
void ch_half(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    reply(c, r, a, a, HALF);
}
int ch_inv(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    reply(c, r, a, a, INV);
    return inverse_status;
}
#include "calls.inc"

void curve_case(void)
{
    ch_num in, out, n, t, expected;
    curve f;
    int status;
    init();
    in = nondet_num();
    inverse_status = nondet_int();
    ASSUME(inverse_status == 0 || inverse_status == 1);
    n = expect(ADD, in, ctx.two);
    n = expect(HALF, n, n);
    n = expect(HALF, n, n);
    start_curve(&ctx, &f, &in);
    REQUIRE(cursor == 3 && SAME(&f.n,&n) && SAME(&f.d,&ctx.one));
    f = nondet_curve();
    t = expect(INV, f.d, f.d);
    t = expect(MUL, t, f.n);
    t = expect(ADD, t, t);
    t = expect(ADD, t, t);
    expected = expect(SUB, t, ctx.two);
    status = finish_curve(&ctx, &out, &f);
    REQUIRE(cursor == 8 && cursor == written);
    REQUIRE(status == inverse_status && SAME(&out,&expected));
}
#endif
