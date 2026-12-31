/* Frama-C Eva test driver. Excluded from the C90 library. */
#include <__fc_builtin.h>
#include "../../field.c"
#if PROFILE == 128
#define N 75
#define PK 65
#define SK 38
#define CT 250
#define M 130
#define BITS 520
#elif PROFILE == 192
#define N 104
#define PK 97
#define SK 52
#define CT 374
#define M 194
#define BITS 777
#elif PROFILE == 256
#define N 131
#define PK 129
#define SK 66
#define CT 498
#define M 258
#define BITS 1030
#else
#error "missing profile"
#endif
#define S (4*PROFILE+1-N)
#define W ((BITS+CH_W-1)/CH_W)
#define ANY(x) Frama_C_make_unknown((char *)&(x),sizeof (x))

static ch_ctx ctx;
void dimensions(void)
{
    int ok;
    unsigned i;
    ok = ch_init(&ctx, PROFILE);
    /*@ assert ok == 1; */
    /*@ assert ctx.n == N && ctx.words == W && ctx.profile == PROFILE; */
    /*@ assert ctx.salt_bits == S && ctx.sizes.pk_bytes == PK; */
    /*@ assert ctx.sizes.sk_bytes == SK && ctx.sizes.ct_bytes == CT; */
    /*@ assert ctx.sizes.m_bytes == M; */
    for (i = 0; i < N; ++i) {
        /*@ assert 3 <= ctx.primes[i] <= 911; */
    }
    i = ch_bits(&ctx.p);
    /*@ assert i == BITS; */
}

static int dimension_model(ch_ctx *c, unsigned profile)
{
    /*@ assert profile == PROFILE; */
    ANY(*c);
    c->n = N;
    c->words = W;
    c->salt_bits = S;
    c->sizes.pk_bytes = PK;
    c->sizes.sk_bytes = SK;
    c->sizes.ct_bytes = CT;
    c->sizes.m_bytes = M;
    c->profile = PROFILE;
    return 1;
}

#define ch_init dimension_model

int ch_act(const ch_ctx *c, ch_num *out, const ch_num *a, const signed char *e)
{
    /*@ assert c->n == N; */
    /*@ assert \initialized(e + (0 .. N-1)); */
    /*@ assert \initialized(a); */
    ANY(*out);
    return Frama_C_interval(0,1);
}

int ch_valid(const ch_ctx *c, const ch_num *a)
{
    /*@ assert c->n == N; */
    /*@ assert \initialized(a); */
    return Frama_C_interval(0,1);
}

#include "../../shake.h"
void ch_shake(unsigned char *out, size_t n, const unsigned char *in, size_t len)
{
    /*@ assert len == 25 + PK + M; */
    /*@ assert n == 32 || n == (4*N+S+7)/8; */
    /*@ assert \initialized(in + (0 .. len-1)); */
    Frama_C_make_unknown((char *)out,n);
}

/*@ requires \valid(acc + (0 .. n-1));
    requires n == CT || n == M;
    requires \initialized(acc + (0 .. n-1));
    requires \initialized(v);
    assigns acc[0 .. n-1] \from acc[0 .. n-1], *v, *c;
    ensures \initialized(acc + (0 .. n-1));
 */
static void append(const ch_ctx *c, unsigned char *acc, size_t n, const ch_num *v);
/*@ requires \valid(a + (0 .. n-1));
    requires n == CT || n == M;
    requires \initialized(a + (0 .. n-1));
    requires \valid(v);
    assigns a[0 .. n-1], *v \from a[0 .. n-1], *c;
    ensures \initialized(a + (0 .. n-1)) && \initialized(v);
 */
static void pop(const ch_ctx *c, unsigned char *a, size_t n, ch_num *v);

#include "chord-split.c"

static unsigned char pk[PK], sk[SK], ct[CT], key[32];

static int draw(void *arg, unsigned char *dst, size_t n)
{
    /*@ assert n == M || n == SK; */
    Frama_C_make_unknown((char *)dst,n);
    return Frama_C_interval(0,1);
}

void generation(void)
{
    int r;
    ANY(pk);
    ANY(sk);
    r = ch_keygen(PROFILE,pk,PK,sk,SK,draw,0);
    /*@ assert r == CH_OK || r == CH_RANDOM || r == CH_INTERNAL || r == CH_RETRY; */
    Frama_C_show_each_keygen(r);
}

void sending(void)
{
    int r;
    ANY(pk);
    ANY(ct);
    ANY(key);
    r = ch_encaps(PROFILE,ct,CT,key,32,pk,PK,draw,0);
    /*@ assert r == CH_OK || r == CH_INVALID || r == CH_RANDOM ||
               r == CH_INTERNAL || r == CH_RETRY; */
    Frama_C_show_each_encaps(r);
}

void receiving(void)
{
    int r;
    ANY(sk);
    ANY(ct);
    ANY(key);
    r = ch_decaps(PROFILE,key,32,ct,CT,sk,SK);
    /*@ assert r == CH_OK || r == CH_INVALID || r == CH_REJECT || r == CH_INTERNAL; */
    Frama_C_show_each_decaps(r);
}
