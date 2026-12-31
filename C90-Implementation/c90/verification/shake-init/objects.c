/* Typed C objects for the byte operations at both proof boundaries. */
#include "../../shake.c"
#include "../../field.c"

extern unsigned long nondet_word(void);
extern void __CPROVER_assert(int, const char *);

void shake_objects(void)
{
    lane a[25], b[25], c[5], d;
    unsigned i;
    for (i = 0; i < 25; ++i) {
        a[i].lo = nondet_word();
        a[i].hi = nondet_word();
        b[i].lo = nondet_word();
        b[i].hi = nondet_word();
    }
    for (i = 0; i < 5; ++i) {
        c[i].lo = nondet_word();
        c[i].hi = nondet_word();
    }
    d.lo = nondet_word();
    d.hi = nondet_word();
    memset(a, 0, sizeof a);
    for (i = 0; i < 25; ++i) {
        __CPROVER_assert(a[i].lo == 0 && a[i].hi == 0, "zero lane representation");
    }
    wipe(&d, sizeof d);
    wipe(b, sizeof b);
    wipe(c, sizeof c);
    __CPROVER_assert(d.lo == 0 && d.hi == 0, "scalar erasure");
    for (i = 0; i < 25; ++i) {
        __CPROVER_assert(b[i].lo == 0 && b[i].hi == 0, "state erasure");
    }
    for (i = 0; i < 5; ++i) {
        __CPROVER_assert(c[i].lo == 0 && c[i].hi == 0, "column erasure");
    }
}

void point_objects(void)
{
    unsigned char prefix[14], frame[18+CH_PK_MAX], previous[18+CH_PK_MAX];
    unsigned char raw[CH_PK_MAX];
    ch_num t;
    unsigned i;
    for (i = 0; i < sizeof prefix; ++i) prefix[i] = (unsigned char)nondet_word();
    for (i = 0; i < sizeof frame; ++i) {
        previous[i] = (unsigned char)nondet_word();
        frame[i] = previous[i];
    }
    for (i = 0; i < sizeof raw; ++i) raw[i] = (unsigned char)nondet_word();
    for (i = 0; i < CH_LIMBS; ++i) t.v[i] = (ch_word)nondet_word();
    memcpy(frame, prefix, sizeof prefix);
    for (i = 0; i < sizeof prefix; ++i) {
        __CPROVER_assert(frame[i] == prefix[i], "copy prefix");
    }
    for (i = sizeof prefix; i < sizeof frame; ++i) {
        __CPROVER_assert(frame[i] == previous[i], "copy extent");
    }
    ch_clear(&t, sizeof t);
    ch_clear(frame, sizeof frame);
    ch_clear(raw, sizeof raw);
    for (i = 0; i < CH_LIMBS; ++i) {
        __CPROVER_assert(t.v[i] == 0, "limb erasure");
    }
    for (i = 0; i < sizeof frame; ++i) {
        __CPROVER_assert(frame[i] == 0, "frame erasure");
    }
    for (i = 0; i < sizeof raw; ++i) {
        __CPROVER_assert(raw[i] == 0, "digest erasure");
    }
}

/* Universal bit length and the two frame-width statements from point.c. */
void point_width(void)
{
    ch_num a;
    unsigned bits, i, j, bit;
    unsigned char raw[1], supplied;
    size_t len;
    for (i = 0; i < CH_LIMBS; ++i) a.v[i] = (ch_word)nondet_word();
    bits = ch_bits(&a);
    __CPROVER_assert(bits <= CH_LIMBS * CH_W, "bit length fits object");
    j = (unsigned)nondet_word();
    if (j < CH_LIMBS * CH_W) {
        bit = (unsigned)((a.v[j / CH_W] >> (j % CH_W)) & 1U);
        __CPROVER_assert(j < bits || bit == 0, "higher bits clear");
        __CPROVER_assert(j + 1 != bits || bit == 1, "highest bit present");
    }
    if (a.v[0] != 0 && a.v[CH_LIMBS-1] <= 255) {
        __CPROVER_assert(1 <= bits && bits <= 8 * CH_PK_MAX, "caller width");
    }
    if (bits > 0) {
        supplied = (unsigned char)nondet_word();
        raw[0] = supplied;
        len = (bits + 7) / 8;
        raw[0] &= (unsigned char)(255U >> (len * 8 + 1 - bits));
        __CPROVER_assert(8 * (len - 1) < bits && bits <= 8 * len, "minimal byte width");
        __CPROVER_assert(raw[0] == supplied % (1U << ((bits - 1) % 8)), "exact top byte");
    }
}
