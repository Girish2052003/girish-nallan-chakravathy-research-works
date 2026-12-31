/* Independent public test for the Chord x-coordinate scalar ladder.
 * Compile this file with field.c, point.c and shake.c. The include brings
 * the real static routine into scope, so do not link action.c separately. */
#ifndef CH_TEST_TINY
#error Requires CH_TEST_TINY
#endif
#include <stdio.h>
#include <stdlib.h>
#include "../action.c"

#define MOD 419U
#define INF MOD
#define REQUIRE(test) do { if (!(test)) { \
    fprintf(stderr, "affine.c line %d failed\n", __LINE__); \
    exit(EXIT_FAILURE); } } while (0)

typedef struct { unsigned x, y; } lift;

static unsigned inverse[MOD], root[MOD];
static ch_num mont[MOD];

static unsigned product(unsigned a, unsigned b)
{
    return (unsigned)((unsigned long)a * b % MOD);
}

static unsigned sum(unsigned a, unsigned b)
{
    return (a + b) % MOD;
}

static unsigned difference(unsigned a, unsigned b)
{
    return (a + MOD - b) % MOD;
}

static unsigned cubic(unsigned a, unsigned x)
{
    return product(x, sum(product(x, sum(x, a)), 1));
}

/* B*y^2 = x^3+A*x^2+x, with B either 1 or -1. */
static lift add_affine(unsigned a, unsigned b, lift p, lift q)
{
    lift r;
    unsigned slope, dx, dy;
    r.x = INF;
    r.y = 0;
    if (p.x == INF) return q;
    if (q.x == INF) return p;
    if (p.x == q.x) {
        if (sum(p.y, q.y) == 0) return r;
        REQUIRE(p.y == q.y);
        dy = sum(product(p.x, sum(product(3, p.x), product(2, a))), 1);
        dx = product(2, product(b, p.y));
    } else {
        dx = difference(q.x, p.x);
        dy = difference(q.y, p.y);
    }
    REQUIRE(dx != 0);
    slope = product(dy, inverse[dx]);
    r.x = difference(product(b, product(slope, slope)), sum(a, sum(p.x, q.x)));
    r.y = difference(product(slope, difference(p.x, r.x)), p.y);
    return r;
}

static void setup(const ch_ctx *c)
{
    unsigned x, y;
    for (x = 0; x < MOD; ++x) {
        ch_set(&mont[x], x);
        ch_mont(c, &mont[x], &mont[x]);
        root[x] = MOD;
        if (x != 0) {
            for (y = 1; product(x,y) != 1 && y < MOD; ++y)
                ;
            REQUIRE(y < MOD);
            inverse[x] = y;
        }
    }
    for (y = 0; y < MOD; ++y) root[product(y,y)] = y;
}

static unsigned value(const ch_ctx *c, const ch_num *m)
{
    ch_num t;
    unsigned i;
    ch_norm(c, &t, m);
    REQUIRE(t.v[0] < MOD);
    for (i = 1; i < CH_LIMBS; ++i) REQUIRE(t.v[i] == 0);
    return (unsigned)t.v[0];
}

/* First representative uses unit denominators. The second scales the
 * point and the curve parameters independently by nonzero field factors. */
static void check(const ch_ctx *c, const curve *f, unsigned a, unsigned x,
                  unsigned scalar, unsigned expected, unsigned scale)
{
    unsigned u, v, r, d;
    point p;
    curve g;
    ch_num k;

    u = scale ? 2 + ((a + 11U * x) % (MOD - 2)) : 1;
    v = scale ? 2 + ((x + 7U * a) % (MOD - 2)) : 1;
    g = *f;
    if (scale) {
        g.n = mont[product(product(sum(a, 2), inverse[4]), v)];
        g.d = mont[v];
    }
    p.x = mont[x == INF ? u : product(x, u)];
    p.z = mont[x == INF ? 0 : u];
    ch_set(&k, scalar);
    REQUIRE(multiple(c, &p, &p, &k, &g) == 1);
    r = value(c, &p.x);
    d = value(c, &p.z);
    if (expected == INF) {
        REQUIRE(r != 0 && d == 0);
    } else if (d == 0 || r != product(expected, d)) {
        fprintf(stderr, "A=%u x=%u k=%u rep=%u got (%u,%u) expected %u\n",
                a, x, scalar, scale, r, d, expected);
        exit(EXIT_FAILURE);
    }
}

int main(void)
{
    ch_ctx ctx;
    curve f;
    lift p, r;
    unsigned a, b, x, y2, k, scalars, curves;
    unsigned long ordinary, twist, shared, count, infinity;
    REQUIRE(ch_init(&ctx, 0) && ctx.words == 1 && ctx.p.v[0] == MOD);
    setup(&ctx);
    curves = scalars = 0;
    ordinary = twist = shared = count = infinity = 0;
    for (a = 0; a < MOD; ++a) {
        if (a == 2 || a == MOD - 2) continue;
        ++curves;
        start_curve(&ctx, &f, &mont[a]);
        REQUIRE(value(&ctx, &f.d) == 1);
        REQUIRE(value(&ctx, &f.n) == product(sum(a, 2), inverse[4]));
        for (x = 0; x <= INF; ++x) {
            p.x = x;
            p.y = 0;
            b = 1;
            if (x != INF) {
                y2 = cubic(a, x);
                if (y2 == 0) {
                    ++shared;
                } else if (root[y2] != MOD) {
                    ++ordinary;
                    REQUIRE(root[MOD - y2] == MOD);
                    p.y = root[y2];
                } else {
                    ++twist;
                    REQUIRE(root[MOD - y2] != MOD);
                    p.y = root[MOD - y2];
                    b = MOD - 1;
                }
                REQUIRE(product(b, product(p.y, p.y)) == y2);
            }
            r.x = INF; r.y = 0;
            scalars = 0;
            for (k = 1; k <= 421; ++k) {
                r = add_affine(a, b, r, p);
                if (420 % k != 0 && k != 419 && k != 421) continue;
                if (r.x != INF)
                    REQUIRE(product(b, product(r.y, r.y)) == cubic(a, r.x));
                check(&ctx, &f, a, x, k, r.x, 0);
                check(&ctx, &f, a, x, k, r.x, 1);
                ++scalars;
                count += 2;
                if (r.x == INF) infinity += 2;
            }
            REQUIRE(scalars == 26);
        }
    }
    REQUIRE(curves == 417 && count == 9107280UL);
    REQUIRE(ordinary == 86945UL && twist == ordinary && shared == 833UL);
    REQUIRE(infinity == 212292UL);
    printf("F_419, %u-bit limbs: %u curves, %lu inputs, %u scalars, two representations\n",
           (unsigned)CH_W, curves, ordinary + twist + shared + curves, scalars);
    printf("Ordinary nonzero %lu, twist nonzero %lu, y=0 %lu, infinity %u\n",
           ordinary, twist, shared, curves);
    printf("%lu in-place comparisons passed, including %lu infinity outputs\n",
           count, infinity);
    return 0;
}
