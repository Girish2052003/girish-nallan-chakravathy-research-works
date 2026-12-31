/* CBMC drivers include the selected C90 source without rewriting it.
 * All nondeterministic objects below are arbitrary initialized test inputs.
 * No driver is part of the production library. */
#include <assert.h>
#include "field.c"
#include "action.c"
#include "chord.c"
#include "point.c"
#include "shake.c"

extern unsigned nondet_unsigned(void);
extern unsigned char nondet_byte(void);
extern ch_num nondet_num(void);

typedef unsigned __CPROVER_bitvector[CH_LIMBS * CH_W + 1] wide;

static wide natural(const ch_num *a)
{
    typedef unsigned __CPROVER_bitvector[CH_LIMBS * CH_W] packed;
    packed r;
    assert(sizeof r == sizeof *a);
    memcpy(&r, a, sizeof r);
    return (wide)r;
}

void integer_case(void)
{
    ch_num a = nondet_num(), b = nondet_num(), r;
    wide x = natural(&a), y = natural(&b);
    wide radix = (wide)1 << (CH_LIMBS*CH_W);
    unsigned bit = nondet_unsigned() & 1;
    assert(ch_lt(&a, &b) == (x < y));
    assert(ch_cmp(&a, &b) == (x > y) - (x < y));
    assert(ch_zero(&a) == (x == 0));
    ch_iadd(&r, &a, &b);
    assert(natural(&r) == ((x+y) & (radix-1)));
    ch_isub(&r, &a, &b);
    assert(natural(&r) == ((x-y) & (radix-1)));
    ch_select(&a, &b, bit);
    assert(natural(&a) == (bit ? y : x));
}

void serialization_case(void)
{
    ch_num a = nondet_num(), b;
    unsigned char bytes[CH_LIMBS*(CH_W/8)];
    unsigned i;
    wide x = natural(&a);
    ch_write(bytes, sizeof bytes, &a);
    for (i = 0; i < sizeof bytes; ++i)
        assert(bytes[sizeof bytes-1-i] == (unsigned char)(x >> (i*8)));
    ch_read(&b, bytes, sizeof bytes);
    assert(natural(&b) == x);
}

void field_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), r;
    wide x = natural(&a), y = natural(&b), p, sum;
    ctx.words = CH_LIMBS;
    ctx.p = nondet_num();
    p = natural(&ctx.p);
    __CPROVER_assume((p & 1) == 1 && p > 2);
    __CPROVER_assume(p < ((wide)1 << (CH_LIMBS*CH_W-2)));
    __CPROVER_assume(x < p && y < p);
    ch_add(&ctx, &r, &a, &b);
    sum = x+y;
    assert(natural(&r) == (sum >= p ? sum-p : sum));
    ch_sub(&ctx, &r, &a, &b);
    assert(natural(&r) == (x < y ? x+p-y : x-y));
    ch_half(&ctx, &a, &a);
    assert(natural(&a) == ((x & 1) ? (x+p)>>1 : x>>1));
}

void bytes_case(void)
{
    unsigned char src[CH_KEY_BYTES], dst[CH_KEY_BYTES], original[CH_KEY_BYTES];
    unsigned i, choose = nondet_unsigned() & 1, use = nondet_unsigned() & 1;
    for (i = 0; i < CH_KEY_BYTES; ++i) {
        src[i] = nondet_byte();
        original[i] = nondet_byte();
        dst[i] = original[i];
    }
    pick(dst, src, CH_KEY_BYTES, choose);
    for (i = 0; i < CH_KEY_BYTES; ++i)
        assert(dst[i] == (choose ? src[i] : original[i]));
    keep(dst, CH_KEY_BYTES, use);
    for (i = 0; i < CH_KEY_BYTES; ++i)
        assert(dst[i] == (use ? (choose ? src[i] : original[i]) : 0));
    output(dst, CH_KEY_BYTES, CH_KEY_BYTES);
    for (i = 0; i < CH_KEY_BYTES; ++i) assert(!dst[i]);
}

static void planned(unsigned n)
{
    unsigned stop, round, start, end, steps = 0;
    assert(n > 0 && n <= CH_MAX_N);
    assert(BATCH == 24 && ROUNDS == 56 && CH_MAX_N == 131);
    for (round = 0; round < ROUNDS; ++round) {
        stop = prefix_count(n, round);
        assert(stop >= 1 && stop <= n);
        if (round < 18) assert(stop == n);
        if (round >= 18 && round < 24) assert(stop == (n > 24 ? 24 : n));
        if (round >= 24 && round < 32) assert(stop == (n > 6 ? 6 : n));
        if (round >= 32) assert(stop == 1);
        for (start = 0; start < stop; start += BATCH) {
            end = start + BATCH;
            if (end > stop) end = stop;
            assert(start < end && end <= n && end - start <= BATCH);
            ++steps;
        }
    }
    assert(steps == 18 * ((n + BATCH - 1) / BATCH) + 38);
    assert(steps <= 146);
}

void schedule_case(void)
{
    planned(75);
    planned(104);
    planned(131);
}

static void tape_check(unsigned profile, unsigned n, unsigned salt)
{
    ch_ctx ctx;
    ch_sizes s;
    unsigned char raw[CH_G_MAX], sk[CH_SK_MAX];
    signed char a[CH_MAX_N], b[CH_MAX_N];
    unsigned i, glen = (4*n + salt + 7)/8;
    unsigned pos, joined;
    assert(ch_get_sizes(profile, &s) == CH_OK);
    assert(s.sk_bytes == (n+1)/2 && s.sk_bytes <= CH_SK_MAX);
    assert(s.m_bytes <= CH_M_MAX && s.pk_bytes <= CH_PK_MAX);
    assert(s.ct_bytes <= CH_CT_MAX && glen <= CH_G_MAX);
    ctx.n = n;
    for (i = 0; i < glen; ++i) raw[i] = nondet_byte();
    for (i = 0; i < s.sk_bytes; ++i) sk[i] = nondet_byte();
    exponents(&ctx, a, raw, glen, salt);
    exponents(&ctx, b, sk, s.sk_bytes, 0);
    for (i = 0; i < n; ++i) {
        pos = 4*(n-1-i) + salt;
        joined = raw[glen-1-pos/8];
        if (pos/8 + 1 < glen)
            joined |= (unsigned)raw[glen-2-pos/8] << 8;
        assert(a[i] == (int)((joined >> (pos%8)) & 15)-8);
        pos = 4*(n-1-i);
        joined = sk[s.sk_bytes-1-pos/8];
        assert(b[i] == (int)((joined >> (pos%8)) & 15)-8);
        assert(-8 <= a[i] && a[i] <= 7 && -8 <= b[i] && b[i] <= 7);
    }
}

void tapes_case(void)
{
    tape_check(128, 75, 438);
    tape_check(192, 104, 665);
    tape_check(256, 131, 894);
}

void guards_case(void)
{
    ch_sizes s;
    unsigned char kept[CH_KEY_BYTES];
    unsigned i;
    assert(ch_get_sizes(128, 0) == CH_INVALID);
    assert(ch_get_sizes(0, &s) == CH_INVALID);
    assert(ch_keygen(0, 0, 0, 0, 0, 0, 0) == CH_INVALID);
    assert(ch_encaps(0, 0, 0, 0, 0, 0, 0, 0, 0) == CH_INVALID);
    assert(ch_decaps(0, 0, 0, 0, 0, 0, 0) == CH_INVALID);
    output(0, 1, 1);
    for (i = 0; i < CH_KEY_BYTES; ++i) kept[i] = 123;
    output(kept, CH_KEY_BYTES + 1, CH_KEY_BYTES);
    for (i = 0; i < CH_KEY_BYTES; ++i) assert(kept[i] == 123);
}

void rotate_case(void)
{
    typedef unsigned __CPROVER_bitvector[64] u64;
    lane x, y;
    u64 w, expect;
    unsigned b = nondet_unsigned();
    __CPROVER_assume(b < 64);
    x.lo = nondet_unsigned();
    x.hi = nondet_unsigned();
    w = ((u64)x.hi << 32) | x.lo;
    y = rotate(x, b);
    expect = b ? ((w << b) | (w >> (64-b))) : w;
    assert(y.lo == (expect & MASK32));
    assert(y.hi == expect >> 32);
}

void tinyappend_case(void)
{
    ch_ctx c;
    unsigned char acc[4];
    unsigned i, x = nondet_unsigned(), v = nondet_unsigned();
    ch_num t;
    __CPROVER_assume(x < 256U*210U*210U && v < 210);
    c.sizes.pk_bytes = 1;
    ch_set(&c.half, 210);
    ch_set(&t, v);
    for (i = 0; i < 4; ++i) acc[3-i] = (unsigned char)(x >> (8*i));
    append(&c, acc, 4, &t);
    for (i = 0; i < 4; ++i)
        assert(acc[3-i] == (unsigned char)((x*210 + v) >> (8*i)));
}

void tinypop_case(void)
{
    ch_ctx c;
    unsigned char acc[2];
    unsigned x = nondet_unsigned() & 65535U;
    ch_num t;
    ch_set(&c.half, 210);
    acc[0] = (unsigned char)(x >> 8);
    acc[1] = (unsigned char)x;
    pop(&c, acc, 2, &t);
    assert(natural(&t) < 210);
    assert(((unsigned)acc[0] * 256 + acc[1])*210U + t.v[0] == x);
}

void configuration_case(void)
{
    assert(CHAR_BIT == 8 && sizeof(unsigned) == 4);
#ifdef CH_SMALL
    assert(CH_W == 16 && CH_LIMBS == 65);
    assert(sizeof(unsigned long) == 4 && sizeof(void *) == 4);
#else
    assert(CH_W == 32 && CH_LIMBS == 33);
    assert(sizeof(unsigned long) == 8 && sizeof(void *) == 8);
#endif
    assert(sizeof(ch_word) * 8 == CH_W);
    assert(sizeof(ch_num) == sizeof(ch_word)*CH_LIMBS);
}

void wordfield_case(void)
{
    ch_ctx ctx;
    ch_num a, b, r;
    unsigned long p = nondet_unsigned(), x = nondet_unsigned(), y = nondet_unsigned();
    unsigned i;
    __CPROVER_assume((p & 1) && p > 2 && p < (1UL << (CH_W-2)));
    __CPROVER_assume(x < p && y < p);
    ctx.words = 1;
    ch_set(&ctx.p, p);
    ch_set(&a, x);
    ch_set(&b, y);
    ch_add(&ctx, &r, &a, &b);
    assert(r.v[0] == (x+y >= p ? x+y-p : x+y));
    for (i = 1; i < CH_LIMBS; ++i) assert(!r.v[i]);
    ch_sub(&ctx, &r, &a, &b);
    assert(r.v[0] == (x < y ? x+p-y : x-y));
    for (i = 1; i < CH_LIMBS; ++i) assert(!r.v[i]);
    ch_half(&ctx, &a, &a);
    assert(a.v[0] == ((x&1) ? (x+p)/2 : x/2));
    for (i = 1; i < CH_LIMBS; ++i) assert(!a.v[i]);
}

void fieldbounds_case(void)
{
    ch_ctx ctx;
    ch_num a = nondet_num(), b = nondet_num(), r;
    unsigned d = nondet_unsigned() & 65535U;
    __CPROVER_assume(d != 0);
    ctx.words = CH_LIMBS;
    ctx.p = nondet_num();
    ctx.factor = (ch_word)nondet_unsigned();
    ch_add(&ctx, &r, &a, &b);
    ch_sub(&ctx, &r, &a, &b);
    ch_half(&ctx, &r, &a);
    ch_scale(&r, d);
    (void)ch_div(&r, d);
    ch_mul(&ctx, &a, &a, &b);
    (void)ch_bound(&ctx, &a);
}

void compare_case(void)
{
    unsigned char a[CH_M_MAX], b[CH_M_MAX];
    unsigned i, less = 0;
    for (i = 0; i < CH_M_MAX; ++i) {
        a[i] = nondet_byte();
        b[i] = nondet_byte();
    }
    for (i = CH_M_MAX; i > 0; --i) {
        if (a[i-1] != b[i-1]) less = (a[i-1] < b[i-1]);
    }
    assert(below(a, b, CH_M_MAX) == less);
}

void permutation_case(void)
{
    lane a[25];
    unsigned i;
    for (i = 0; i < 25; ++i) {
        a[i].hi = nondet_unsigned();
        a[i].lo = nondet_unsigned();
    }
    permute(a);
}

void tinymul_case(void)
{
    ch_ctx c;
    ch_num a, b;
    unsigned long x = nondet_unsigned() & 511U;
    unsigned long y = nondet_unsigned() & 511U;
    unsigned long inverse = CH_W == 32 ? 226 : 324;
    unsigned i;
    __CPROVER_assume(x < 419 && y < 419);
    c.words = 1;
    c.factor = (ch_word)(CH_W == 32 ? 2316617205UL : 50677UL);
    ch_set(&c.p, 419);
    ch_set(&a, x);
    ch_set(&b, y);
    ch_mul(&c, &a, &a, &b);
    assert(a.v[0] == (x*y*inverse) % 419);
    for (i = 1; i < CH_LIMBS; ++i) assert(!a.v[i]);
}

void compareints_case(void)
{
    ch_num a = nondet_num(), b = nondet_num();
    unsigned select = nondet_unsigned() & 1;
    unsigned i, less = 0, equal = 1, nonzero = 0;
    ch_num t;
    for (i = 0; i < CH_LIMBS; ++i) {
        if (a.v[i] != b.v[i]) less = (a.v[i] < b.v[i]);
        equal &= (a.v[i] == b.v[i]);
        nonzero |= (a.v[i] != 0);
    }
    assert(ch_lt(&a, &b) == less);
    assert(ch_cmp(&a, &b) == (equal ? 0 : (less ? -1 : 1)));
    assert(ch_zero(&a) == !nonzero);
    t = a;
    ch_select(&t, &b, select);
    for (i = 0; i < CH_LIMBS; ++i)
        assert(t.v[i] == (select ? b.v[i] : a.v[i]));
}

void shifts_case(void)
{
    ch_num a = nondet_num(), r;
    unsigned i;
    for (i = 0; i < CH_LIMBS; ++i) {
        assert(ch_at(&a, CH_W*i) == (a.v[i] & 1));
        assert(ch_at(&a, CH_W*i+CH_W-1) == (a.v[i] >> (CH_W-1)));
    }
    assert(ch_at(&a, CH_LIMBS*CH_W) == 0);
    ch_set(&r, 0);
    assert(ch_bits(&r) == 0);
    ch_set(&r, 1);
    assert(ch_bits(&r) == 1);
    r.v[CH_LIMBS-1] = (ch_word)(1UL << (CH_W-1));
    assert(ch_bits(&r) == CH_LIMBS*CH_W);
}

/* The multiplication and comparison model covers full-size active arrays.
 * This independent zeroization check covers the maximum ciphertext length. */
void wipebytes_case(void)
{
    unsigned char dst[CH_CT_MAX];
    unsigned i;
    output(dst, CH_CT_MAX, CH_CT_MAX);
    for (i = 0; i < CH_CT_MAX; ++i) assert(!dst[i]);
}

void sizes_case(void)
{
    ch_sizes s;
    unsigned profile = nondet_unsigned();
    int code = ch_get_sizes(profile, &s);
    assert(ch_get_sizes(profile, 0) == CH_INVALID);
    assert((code == CH_OK) == (profile == 128 || profile == 192 || profile == 256));
    if (profile == 128)
        assert(s.pk_bytes == 65 && s.sk_bytes == 38 && s.ct_bytes == 250 && s.m_bytes == 130);
    else if (profile == 192)
        assert(s.pk_bytes == 97 && s.sk_bytes == 52 && s.ct_bytes == 374 && s.m_bytes == 194);
    else if (profile == 256)
        assert(s.pk_bytes == 129 && s.sk_bytes == 66 && s.ct_bytes == 498 && s.m_bytes == 258);
    else assert(code == CH_INVALID);
}

void absorb_case(void)
{
    lane a[25];
    unsigned index = nondet_unsigned(), i;
    unsigned char value = nondet_byte();
    __CPROVER_assume(index < 136);
    memset(a, 0, sizeof a);
    absorb(a, index, value);
    for (i = 0; i < 25; ++i) {
        unsigned long low = index/4 == 2*i ? (unsigned long)value << (8*(index%4)) : 0;
        unsigned long high = index/4 == 2*i+1 ? (unsigned long)value << (8*(index%4)) : 0;
        assert(a[i].lo == low && a[i].hi == high);
    }
}

void tinymessage_case(void)
{
    ch_ctx c;
    pair m;
    unsigned char out[2];
    unsigned x = nondet_byte(), y = nondet_byte();
    __CPROVER_assume(x < 210 && y < 210);
    c.sizes.pk_bytes = 1;
    c.sizes.m_bytes = 2;
    ch_set(&c.half, 210);
    ch_set(&m.x, x);
    ch_set(&m.y, y);
    message(&c, out, &m);
    assert(((unsigned)out[0] << 8) + out[1] == x*210U + y);
}

static void profile_io(unsigned width)
{
    unsigned char src[CH_PK_MAX], out[CH_PK_MAX];
    ch_num t;
    unsigned i;
    for (i = 0; i < width; ++i) src[i] = nondet_byte();
    ch_read(&t, src, width);
    assert(natural(&t) < ((wide)1 << (8*width)));
    ch_write(out, width, &t);
    for (i = 0; i < width; ++i) assert(src[i] == out[i]);
}

void profileio_case(void)
{
    profile_io(65);
    profile_io(97);
    profile_io(129);
}

void wordpair_case(void)
{
    ch_ctx ctx;
    ch_num a, b, r;
    wide x, y, p;
    ctx.words = 2;
    ch_set(&a, nondet_unsigned());
    ch_set(&b, nondet_unsigned());
    ch_set(&ctx.p, nondet_unsigned());
    a.v[1] = (ch_word)nondet_unsigned();
    b.v[1] = (ch_word)nondet_unsigned();
    ctx.p.v[1] = (ch_word)nondet_unsigned();
    x = natural(&a);
    y = natural(&b);
    p = natural(&ctx.p);
    __CPROVER_assume((p & 1) && p > 2);
    __CPROVER_assume(p < ((wide)1 << (2*CH_W-2)));
    __CPROVER_assume(x < p && y < p);
    ch_add(&ctx, &r, &a, &b);
    assert(natural(&r) == (x+y >= p ? x+y-p : x+y));
    ch_sub(&ctx, &r, &a, &b);
    assert(natural(&r) == (x < y ? x+p-y : x-y));
    ch_half(&ctx, &a, &a);
    assert(natural(&a) == ((x&1) ? (x+p)>>1 : x>>1));
}
