/* SHAKE256 for the Chord research build. Each lane is a pair of 32-bit
 * halves in unsigned long. No dependence on host byte order or long long. */
#include "shake.h"
#include <limits.h>
#include <string.h>
#if CHAR_BIT != 8
#error Chord requires eight-bit bytes
#endif
#define MASK32 0xffffffffUL
#define RATE 136U

typedef struct { unsigned long lo, hi; } lane;

static lane rotate(lane x, unsigned b)
{
    lane z;
    unsigned long tmp;
    if (b >= 32) {
        tmp = x.lo;
        x.lo = x.hi;
        x.hi = tmp;
        b -= 32;
    }
    if (!b) return x;
    z.lo = ((x.lo << b) | (x.hi >> (32 - b))) & MASK32;
    z.hi = ((x.hi << b) | (x.lo >> (32 - b))) & MASK32;
    return z;
}

static lane xor_lane(lane a, lane b)
{
    a.lo ^= b.lo;
    a.hi ^= b.hi;
    return a;
}

static void wipe(void *ptr, size_t n)
{
    volatile unsigned char *p;
    p = (volatile unsigned char *)ptr;
    while (n) {
        *p++ = 0;
        --n;
    }
}

static void permute(lane a[25])
{
    static const unsigned offsets[25] = {
        0,1,62,28,27,36,44,6,55,20,3,10,43,25,39,41,45,15,21,8,18,2,61,56,14
    };
    static const lane rc[24] = {
        {1UL,0UL}, {0x8082UL,0UL}, {0x808aUL,0x80000000UL},
        {0x80008000UL,0x80000000UL}, {0x808bUL,0UL}, {0x80000001UL,0UL},
        {0x80008081UL,0x80000000UL}, {0x8009UL,0x80000000UL},
        {0x8aUL,0UL}, {0x88UL,0UL}, {0x80008009UL,0UL}, {0x8000000aUL,0UL},
        {0x8000808bUL,0UL}, {0x8bUL,0x80000000UL}, {0x8089UL,0x80000000UL},
        {0x8003UL,0x80000000UL}, {0x8002UL,0x80000000UL}, {0x80UL,0x80000000UL},
        {0x800aUL,0UL}, {0x8000000aUL,0x80000000UL},
        {0x80008081UL,0x80000000UL}, {0x8080UL,0x80000000UL},
        {0x80000001UL,0UL}, {0x80008008UL,0x80000000UL}
    };
    unsigned i, x, y, j, k, r;
    lane b[25], c[5], d;
    for (r = 0; r < 24; ++r) {
        for (x = 0; x < 5; ++x) {
            c[x] = a[x];
            for (y = 1; y < 5; ++y) c[x] = xor_lane(c[x], a[x + 5*y]);
        }
        for (x = 0; x < 5; ++x) {
            d = xor_lane(c[(x + 4)%5], rotate(c[(x + 1)%5], 1));
            for (y = 0; y < 5; ++y) {
                i = x + 5*y;
                b[y + 5*((2*x + 3*y)%5)] = rotate(xor_lane(a[i], d), offsets[i]);
            }
        }
        for (y = 0; y < 5; ++y) {
            for (x = 0; x < 5; ++x) {
                i = 5*y + x;
                j = 5*y + (x+1)%5;
                k = 5*y + (x+2)%5;
                a[i].lo = b[i].lo ^ ((~b[j].lo) & b[k].lo);
                a[i].hi = b[i].hi ^ ((~b[j].hi) & b[k].hi);
            }
        }
        a[0] = xor_lane(a[0], rc[r]);
    }
    wipe(&d, sizeof d);
    wipe(b, sizeof b);
    wipe(c, sizeof c);
}

static unsigned long *half_at(lane *a, unsigned i)
{
    return (i & 4U) ? &a[i/8].hi : &a[i/8].lo;
}

static void absorb(lane *a, unsigned i, unsigned char v)
{
    *half_at(a,i) ^= (unsigned long)v << (8*(i%4));
}

void ch_shake(unsigned char *out, size_t out_len,
              const unsigned char *in, size_t in_len)
{
    lane a[25];
    unsigned i;
    memset(a, 0, sizeof a);
    i = 0;
    while (in_len) {
        absorb(a, i++, *in++);
        if (i == RATE) {
            permute(a);
            i = 0;
        }
        --in_len;
    }
    absorb(a, i, 31);
    absorb(a, RATE - 1, 128);
    i = RATE;
    while (out_len) {
        if (i == RATE) {
            permute(a);
            i = 0;
        }
        *out++ = (unsigned char)(*half_at(a,i) >> (8*(i%4)));
        ++i;
        --out_len;
    }
    wipe(a, sizeof a);
}
