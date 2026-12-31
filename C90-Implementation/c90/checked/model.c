/* CBMC only. The status and produced prefix bytes are unconstrained.
 * The caller and the three primitive KEM operations have the stated
 * valid-storage and side-effect contracts. */
#include <assert.h>
#include "../field.c"
#include "checked.c"

extern unsigned nondet_uint(void);
extern int nondet_int(void);
extern size_t nondet_length(void);
extern ch_packet nondet_packet(void);
extern ch_keypair nondet_pair(void);
extern ch_shared nondet_shared(void);

static ch_keypair pair_out;
static ch_packet packet_out;
static ch_shared shared_out;
static int status;
static int called;
static unsigned t;
static unsigned char in_pk[CH_PK_MAX], in_ct[CH_CT_MAX], in_sk[CH_SK_MAX];
static ch_sizes sizes;
static int provider(void *s, unsigned char *p, size_t n)
{
    (void)s;
    (void)p;
    (void)n;
    return 0;
}
static void check_call(unsigned profile)
{
    assert(!called);
    assert(profile == t);
    assert(t == 128 || t == 192 || t == 256);
    called = 1;
}

int ch_keygen(unsigned profile, unsigned char *pk, size_t p,
              unsigned char *sk, size_t s, ch_rng rng, void *arg)
{
    check_call(profile);
    assert(p == sizes.pk_bytes && s == sizes.sk_bytes);
    assert(p <= CH_PK_MAX && s <= CH_SK_MAX);
    assert(rng == provider && arg == &t);
    memcpy(pk, pair_out.pk, p);
    memcpy(sk, pair_out.sk, s);
    return status;
}
int ch_encaps(unsigned profile, unsigned char *ct, size_t c,
              unsigned char *key, size_t k, const unsigned char *pk,
              size_t p, ch_rng rng, void *arg)
{
    check_call(profile);
    assert(p == sizes.pk_bytes && c == sizes.ct_bytes && k == CH_KEY_BYTES);
    assert(p <= CH_PK_MAX && c <= CH_CT_MAX);
    assert(pk == in_pk && rng == provider && arg == &t);
    memcpy(ct, packet_out.ct, c);
    memcpy(key, packet_out.key, k);
    return status;
}
int ch_decaps(unsigned profile, unsigned char *key, size_t k,
              const unsigned char *ct, size_t c, const unsigned char *sk, size_t s)
{
    check_call(profile);
    assert(c == sizes.ct_bytes && s == sizes.sk_bytes && k == CH_KEY_BYTES);
    assert(s <= CH_SK_MAX && c <= CH_CT_MAX);
    assert(ct == in_ct && sk == in_sk);
    memcpy(key, shared_out.key, k);
    return status;
}

static int init_case(void)
{
    t = nondet_uint();
    called = 0;
    status = nondet_int();
    return ch_get_sizes(t, &sizes) == CH_OK;
}

void keygen_case(void)
{
    ch_keypair a;
    int valid, ok, has;
    ch_rng rng;
    size_t i;
    valid = init_case();
    a = nondet_pair();
    pair_out = nondet_pair();
    has = nondet_uint() != 0;
    rng = nondet_uint() ? provider : 0;
    ok = ch_checked_keygen(t, has ? &a : 0, rng, &t);
    assert(called == (valid && has && rng != 0));
    assert(ok == (called && status == CH_OK));
    if (has) {
        i = nondet_length();
        if (i < CH_PK_MAX)
            assert(a.pk[i] == ((ok && i < sizes.pk_bytes) ? pair_out.pk[i] : 0));
        if (i < CH_SK_MAX)
            assert(a.sk[i] == ((ok && i < sizes.sk_bytes) ? pair_out.sk[i] : 0));
    }
}

void encaps_case(void)
{
    ch_packet b;
    int valid, ok, has;
    ch_rng rng;
    size_t i, n;
    const unsigned char *pk;
    valid = init_case();
    b = nondet_packet();
    packet_out = nondet_packet();
    has = nondet_uint() != 0;
    rng = nondet_uint() ? provider : 0;
    pk = nondet_uint() ? &in_pk[0] : 0;
    n = nondet_length();
    ok = ch_checked_encaps(t, has ? &b : 0, pk,n,rng,&t);
    assert(called == (valid && has && pk && rng && n == sizes.pk_bytes));
    assert(ok == (called && status == CH_OK));
    if (has) {
        i = nondet_length();
        if (i < CH_CT_MAX)
            assert(b.ct[i] == ((ok && i < sizes.ct_bytes) ? packet_out.ct[i] : 0));
        if (i < CH_KEY_BYTES)
            assert(b.key[i] == (ok ? packet_out.key[i] : 0));
    }
}

void decaps_case(void)
{
    ch_shared k;
    int valid, ok, has;
    size_t i, n, s;
    const unsigned char *ct, *sk;
    valid = init_case();
    k = nondet_shared();
    shared_out = nondet_shared();
    has = nondet_uint() != 0;
    ct = nondet_uint() ? &in_ct[0] : 0;
    sk = nondet_uint() ? &in_sk[0] : 0;
    n = nondet_length();
    s = nondet_length();
    ok = ch_checked_decaps(t, has ? &k : 0, ct,n,sk,s);
    assert(called == (valid && has && ct && sk &&
                     n == sizes.ct_bytes && s == sizes.sk_bytes));
    assert(ok == (called && status == CH_OK));
    i = nondet_length();
    if (has && i < CH_KEY_BYTES)
        assert(k.key[i] == (ok ? shared_out.key[i] : 0));
}
