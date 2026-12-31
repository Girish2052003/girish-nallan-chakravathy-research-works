/* Verification only. Use CBMC's exact 64-bit unsigned long long model.
 * The library itself uses C90 split words. */
#include <assert.h>
#include "round.inc"
typedef unsigned long long u64;
extern unsigned nondet_unsigned(void);

static u64 reference_rotate(u64 a, unsigned n)
{
    return n == 0 ? a : (a << n) | (a >> (64-n));
}

/* Generate FIPS 202 Keccak-f[1600] parameters algorithmically. */
static void parameters(unsigned rho[25], u64 iota[24])
{
    unsigned x, y, t, u, b, j, s;
    x = 1;
    y = 0;
    rho[0] = 0;
    for (t = 0; t < 24; ++t) {
        rho[x+5*y] = ((t+1)*(t+2)/2)%64;
        u = y;
        y = (2*x+3*y)%5;
        x = u;
    }
    s = 1;
    for (t = 0; t < 24; ++t) {
        iota[t] = 0;
        for (j = 0; j < 7; ++j) {
            b = (1U << j)-1;
            iota[t] |= (u64)(s & 1U) << b;
            s = ((s << 1) & 255U) ^ ((s & 128U) ? 113U : 0U);
        }
    }
}

/* Pull from inverse pi coordinates instead of scattering forward. */
static void reference(u64 a[25], unsigned round_id)
{
    unsigned x, y, i, rho[25];
    u64 column[5], delta[5], p[25], rc[24];
    parameters(rho,rc);
    for (x = 0; x < 5; ++x)
        column[x] = a[x] ^ a[x+5] ^ a[x+10] ^ a[x+15] ^ a[x+20];
    for (x = 0; x < 5; ++x)
        delta[x] = column[(x+4)%5] ^ reference_rotate(column[(x+1)%5],1);
    for (y = 0; y < 5; ++y) {
        for (x = 0; x < 5; ++x) {
            i = (x + 3*y)%5 + 5*x;
            p[x+5*y] = reference_rotate(a[i] ^ delta[i%5],rho[i]);
        }
    }
    for (i = 0; i < 25; ++i) {
        x = i%5;
        y = i/5;
        a[i] = p[i] ^ ((~p[5*y+(x+1)%5]) & p[5*y+(x+2)%5]);
    }
    a[0] ^= rc[round_id];
}

int main(void)
{
    unsigned i, r;
    lane a[25];
    u64 x[25];
    assert(sizeof(u64) == 8);
    assert(sizeof(unsigned) == 4);
    r = nondet_unsigned();
    __CPROVER_assume(r < 24);
    for (i = 0; i < 25; ++i) {
        a[i].lo = nondet_unsigned();
        a[i].hi = nondet_unsigned();
        x[i] = (u64)a[i].lo | ((u64)a[i].hi << 32);
    }
    one_round(a,r);
    reference(x,r);
    for (i = 0; i < 25; ++i) {
        assert(a[i].lo == (unsigned)x[i]);
        assert(a[i].hi == (unsigned)(x[i] >> 32));
    }
    return 0;
}
