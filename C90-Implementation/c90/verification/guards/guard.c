/* Verification only. The included functions are exact copies through the
 * documented boundary. A positive marker denotes entry to the omitted core. */
#include <assert.h>
#include <string.h>
#include "../../internal.h"

#define ENTER_CORE 1
typedef char model_check[(sizeof(size_t)*CHAR_BIT == ABI_BITS &&
                          sizeof(void *)*CHAR_BIT == ABI_BITS &&
                          sizeof(unsigned)*CHAR_BIT == 32 && CH_W == WORD_BITS &&
                          CH_OK == 0 && CH_INVALID == -1 && CH_REJECT == -3 &&
                          CH_PK_MAX == 129 && CH_SK_MAX == 66 &&
                          CH_CT_MAX == 498 && CH_KEY_BYTES == 32) ? 1 : -1];
typedef struct { ch_num x, y; } pair;
typedef struct { unsigned char v[CH_PK_MAX]; } pk_buffer;
typedef struct { unsigned char v[CH_SK_MAX]; } sk_buffer;
typedef struct { unsigned char v[CH_CT_MAX]; } ct_buffer;
typedef struct { unsigned char v[CH_KEY_BYTES]; } key_buffer;

extern unsigned nondet_unsigned(void);
extern size_t nondet_size(void);
extern ch_sizes nondet_sizes(void);

static int init_success;
static int parser_success;
static int parser_seen;
static int rng_seen;

static int choose(void)
{
    return nondet_unsigned() != 0;
}

static int provider(void *state, unsigned char *p, size_t n)
{
    (void)state;
    (void)p;
    (void)n;
    rng_seen = 1;
    return 0;
}

static int unpack(const ch_ctx *c, const unsigned char *ct, ch_num *v, pair *m)
{
    assert(!parser_seen);
    assert(c != NULL && ct != NULL && v != NULL && m != NULL);
    parser_seen = 1;
    return parser_success;
}

/* A separate proof checks the actual volatile implementation at every
 * width below. Check the exact call sequence and an arbitrary writable
 * byte here, including when two distinct outputs are independently sized. */
static unsigned issued, expected;
static void *addresses[2];
static size_t lengths[2];

static void expect_clear(unsigned char *base, size_t cap, size_t n)
{
    assert(n <= cap);
    if (n != 0) {
        assert(expected < 2);
        addresses[expected] = base + (cap - n);
        lengths[expected] = n;
        ++expected;
    }
}

static void event_clear(void *dst, size_t n)
{
    unsigned char *p;
    size_t i;
    assert(issued < expected && issued < 2);
    assert(dst == addresses[issued]);
    assert(n == lengths[issued]);
    assert(dst != NULL && n != 0);
    assert(n == 32 || n == 38 || n == 52 || n == 65 || n == 66 ||
           n == 97 || n == 129 || n == 250 || n == 374 || n == 498 ||
           n == 1 || n == 2 || n == 4);
    p = (unsigned char *)dst;
    i = nondet_size();
    if (i < n) p[i] = 0;
    ++issued;
}

#include "guards.inc"

#ifdef CLEAR_WIDTH
typedef struct { unsigned char v[CLEAR_WIDTH]; } clear_buffer;
extern clear_buffer nondet_clear(void);

void clear_case(void)
{
    clear_buffer data;
    size_t i;
    data = nondet_clear();
    ch_clear(data.v, sizeof data.v);
    i = nondet_size();
    if (i < sizeof data.v) assert(data.v[i] == 0);
}
#endif

/* Independent expected fields. A zero tuple identifies an unsupported input. */
static ch_sizes reference(unsigned profile)
{
    static const ch_sizes unsupported = {0, 0, 0, 0};
    static const ch_sizes a = {65, 38, 250, 130};
    static const ch_sizes b = {97, 52, 374, 194};
    static const ch_sizes c = {129, 66, 498, 258};
#ifdef CH_TEST_TINY
    static const ch_sizes tiny = {1, 2, 4, 2};
    if (profile == 0) return tiny;
#endif
    if (profile == 128) return a;
    if (profile == 192) return b;
    if (profile == 256) return c;
    return unsupported;
}

void sizes_case(void)
{
    unsigned profile;
    ch_sizes old, actual, want;
    int present, valid, r;
    profile = nondet_unsigned();
    old = nondet_sizes();
    actual = old;
    want = reference(profile);
    present = choose();
    valid = present && want.pk_bytes != 0;
    r = ch_get_sizes(profile, present ? &actual : NULL);
    assert(r == (valid ? CH_OK : CH_INVALID));
    if (!valid) want = old;
    assert(actual.pk_bytes == want.pk_bytes);
    assert(actual.sk_bytes == want.sk_bytes);
    assert(actual.ct_bytes == want.ct_bytes);
    assert(actual.m_bytes == want.m_bytes);
}

static int initialize(ch_sizes spec)
{
    parser_success = choose();
    init_success = choose();
    parser_seen = rng_seen = 0;
    expected = issued = 0;
    return spec.pk_bytes != 0 && init_success;
}

/* Place every writable region at the exact end of a distinct live array.
 * For a non-null output with no permitted writes, n is zero and this returns
 * one-past. Merely forming the pointer is legal. Dereferencing it is not. */
static unsigned char *destination(int present, unsigned char *base, size_t cap, size_t n)
{
    assert(n <= cap);
    return present ? base + (cap - n) : NULL;
}

void generate_case(void)
{
    unsigned profile;
    ch_sizes spec;
    pk_buffer pk;
    sk_buffer sk;
    size_t pn, sn, write_p, write_s;
    int p, s, has_rng, active, entered, r;
    unsigned char token;
    void *state;
    profile = nondet_unsigned();
    spec = reference(profile);
    active = initialize(spec);
    pn = nondet_size();
    sn = nondet_size();
    p = choose();
    s = choose();
    has_rng = choose();
    state = choose() ? (void *)(&token + 1) : NULL;
    write_p = active && p && pn == spec.pk_bytes ? spec.pk_bytes : 0;
    write_s = active && s && sn == spec.sk_bytes ? spec.sk_bytes : 0;
    entered = write_p != 0 && write_s != 0 && has_rng;
    expect_clear(pk.v, sizeof pk.v, write_p);
    expect_clear(sk.v, sizeof sk.v, write_s);
    r = ch_keygen(profile, destination(p,pk.v,sizeof pk.v,write_p), pn,
                  destination(s,sk.v,sizeof sk.v,write_s), sn,
                  has_rng ? provider : (ch_rng)0, state);
    assert(r == (entered ? ENTER_CORE : CH_INVALID));
    assert(!rng_seen);
    assert(issued == expected);
}

void send_case(void)
{
    unsigned profile;
    ch_sizes spec;
    ct_buffer ct;
    key_buffer key;
    size_t cn, kn, pn, write_c, write_k;
    int c, k, p, has_rng, active, entered, r;
    unsigned char token, in;
    void *state;
    profile = nondet_unsigned();
    spec = reference(profile);
    active = initialize(spec);
    cn = nondet_size();
    kn = nondet_size();
    pn = nondet_size();
    c = choose();
    k = choose();
    p = choose();
    has_rng = choose();
    state = choose() ? (void *)(&token + 1) : NULL;
    write_c = active && c && cn == spec.ct_bytes ? spec.ct_bytes : 0;
    write_k = active && k && kn == CH_KEY_BYTES ? CH_KEY_BYTES : 0;
    entered = write_c != 0 && write_k != 0 && p && pn == spec.pk_bytes && has_rng;
    expect_clear(ct.v, sizeof ct.v, write_c);
    expect_clear(key.v, sizeof key.v, write_k);
    r = ch_encaps(profile, destination(c,ct.v,sizeof ct.v,write_c), cn,
                  destination(k,key.v,sizeof key.v,write_k), kn,
                  p ? &in+1 : NULL, pn, has_rng ? provider : (ch_rng)0, state);
    assert(r == (entered ? ENTER_CORE : CH_INVALID));
    assert(!rng_seen);
    assert(issued == expected);
}

void receive_case(void)
{
    unsigned profile;
    ch_sizes spec;
    key_buffer key;
    size_t cn, kn, sn, write_k;
    int k, c, s, active, ready, parse, r;
    unsigned char in_ct, in_sk;
    profile = nondet_unsigned();
    spec = reference(profile);
    active = initialize(spec);
    cn = nondet_size();
    kn = nondet_size();
    sn = nondet_size();
    k = choose();
    c = choose();
    s = choose();
    write_k = active && k && kn == CH_KEY_BYTES ? CH_KEY_BYTES : 0;
    ready = write_k != 0 && c && s && sn == spec.sk_bytes;
    parse = ready && cn == spec.ct_bytes;
    expect_clear(key.v, sizeof key.v, write_k);
    r = ch_decaps(profile, destination(k,key.v,sizeof key.v,write_k), kn,
                  c ? &in_ct+1 : NULL, cn, s ? &in_sk+1 : NULL, sn);
    assert(parser_seen == parse);
    if (!ready) assert(r == CH_INVALID);
    else if (!parse || !parser_success) assert(r == CH_REJECT);
    else assert(r == ENTER_CORE);
    assert(issued == expected);
}
