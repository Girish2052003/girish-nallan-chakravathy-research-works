/* Verification only. Hold every tape fixed except the H result.
 * Use the real C comparison, key mask, re-encryption and checked wrappers. */
#include <assert.h>
#include "../../field.c"
#include "../../shake.h"
#include "../../checked/checked.h"
#if PROFILE == 128
#define P 65
#define S 38
#define C 250
#define N 75
#define SALT 438
#elif PROFILE == 192
#define P 97
#define S 52
#define C 374
#define N 104
#define SALT 665
#elif PROFILE == 256
#define P 129
#define S 66
#define C 498
#define N 131
#define SALT 894
#else
#error Missing profile
#endif
#define M (2*P)
#define K CH_KEY_BYTES
#define R ((4*N+SALT+7)/8)
typedef struct { ch_num x,y; } pair;
typedef struct {
    unsigned char pk[P], sk[S], input[C], image[C], h[2][K], g[R], encoded[M];
    ch_num half, mont, v;
    pair candidate, masked;
} record;
extern record nondet_record(void);
extern unsigned nondet_unsigned(void);
extern size_t nondet_size(void);
static record tape;
static unsigned variant, calls, inserts;
static int from_receiver, valid, parsed, sampled;
static int local_base, local_pad, ephemeral_base, ephemeral_pad;

static int same(const unsigned char *a, const unsigned char *b, size_t n)
{
    size_t i;
    unsigned different;
    different = 0;
    for (i=0;i<n;++i) different |= (a[i] != b[i]);
    return different == 0;
}

static int context(ch_ctx *ctx, unsigned profile)
{
    assert(profile == PROFILE);
    memset(ctx,0,sizeof *ctx);
    ctx->profile = PROFILE;
    ctx->salt_bits = SALT;
    ctx->half = tape.half;
    ctx->n = N;
    assert(ch_get_sizes(profile,&ctx->sizes) == CH_OK);
    assert(ctx->sizes.pk_bytes == P && ctx->sizes.sk_bytes == S);
    assert(ctx->sizes.ct_bytes == C && ctx->sizes.m_bytes == M);
    return 1;
}

static int rng_slot(void *st, unsigned char *dst, size_t n)
{
    (void)st; (void)dst; (void)n;
    assert(0);
    return 0;
}
static void mont(const ch_ctx *ctx, ch_num *a, const ch_num *b)
{
    (void)ctx; (void)b;
    *a = tape.mont;
}
static int validate(const ch_ctx *ctx, const ch_num *a)
{
    (void)ctx; (void)a;
    return valid;
}
static int draw_message(const ch_ctx *ctx, pair *m, ch_rng rng, void *state)
{
    (void)ctx;
    assert(rng == rng_slot && state == &tape);
    *m = tape.candidate;
    return sampled;
}
static int unpack(const ch_ctx *ctx, const unsigned char *ct, ch_num *v, pair *m)
{
    (void)ctx; (void)ct;
    *v = tape.v;
    *m = tape.masked;
    return parsed;
}
static int base_action(const ch_ctx *ctx, ch_num *out, const signed char *e)
{
    (void)ctx; (void)e;
    if (calls == 0) {
        assert(from_receiver);
        ch_read(out,tape.pk,P);
        return local_base;
    }
    assert(calls == 1);
    *out = tape.v;
    return ephemeral_base;
}
static int apply_pad(const ch_ctx *ctx, pair *m, const ch_num *peer,
                     const signed char *e, int sending)
{
    (void)ctx; (void)peer; (void)e;
    if (sending) {
        assert(calls == 1);
        *m = tape.masked;
        return ephemeral_pad;
    }
    assert(from_receiver && calls == 0);
    *m = tape.candidate;
    return local_pad;
}

/* The value of the last append represents all three deterministic appends.
 * The intermediate state is private to the codec. */
static void append(const ch_ctx *ctx, unsigned char *out, size_t n, const ch_num *v)
{
    (void)ctx; (void)v;
    if (inserts == 0) {
        assert(n == M && calls == 0);
        memcpy(out,tape.encoded,M);
    } else {
        assert(inserts <= 3 && n == C && calls == 1);
        if (inserts == 3) memcpy(out,tape.image,C);
    }
    inserts++;
}

void ch_shake(unsigned char *out, size_t len, const unsigned char *frame, size_t n)
{
    assert(variant <= 1 && n == 25+P+M);
    assert(frame[22] == PROFILE/256 && frame[23] == PROFILE%256);
    assert(same(frame+25,tape.pk,P));
    assert(same(frame+25+P,tape.encoded,M));
    if (calls == 0) {
        assert(len == R && frame[24] == 71 && inserts == 1);
        memcpy(out,tape.g,R);
    } else {
        assert(calls == 1 && len == K && frame[24] == 72 && inserts == 4);
        if (variant) memcpy(out,tape.h[1],K);
        else memcpy(out,tape.h[0],K);
    }
    calls++;
}

#define ch_clear(ptr,n) ((void)memset((ptr),0,(n)))
#define ch_init context
#define ch_valid validate
#define ch_mont mont
#include "decision.inc"
#include "../../checked/checked.c"

static void start(unsigned i, int receive)
{
    variant = i;
    calls = 0;
    inserts = 0;
    from_receiver = receive;
}

static void setup(void)
{
    unsigned v;
    tape = nondet_record();
    valid = nondet_unsigned() != 0;
    parsed = nondet_unsigned() != 0;
    v = nondet_unsigned();
    sampled = v == 0 ? CH_RANDOM : v == 1 ? 0 : 1;
    local_base = nondet_unsigned() != 0;
    local_pad = nondet_unsigned() != 0;
    ephemeral_base = nondet_unsigned() != 0;
    ephemeral_pad = nondet_unsigned() != 0;
}
static int nonzero(void)
{
    unsigned i, mask;
    mask = 0;
    for (i=0;i<P;++i) mask |= tape.pk[i];
    return mask != 0;
}
static int public_format(void)
{
    ch_num n;
    ch_read(&n,tape.pk,P);
    return nonzero() && ch_cmp(&n,&tape.half)<0 && valid;
}
static int private_format(void)
{
    return (N % 2 == 0 || tape.sk[0] < 16) && nonzero();
}
static void key_result(const unsigned char *k, int ok)
{
    unsigned j;
    for (j=0;j<K;++j) assert(k[j] == (ok ? tape.h[variant][j] : 0));
}

void receiver_case(void)
{
    ch_shared first, next;
    size_t len;
    int a, b, goal, reached;
    setup();
    len = nondet_size();
    reached = len == C && parsed;
    goal = reached && private_format() && local_base && local_pad &&
           ephemeral_base && ephemeral_pad && same(tape.input,tape.image,C);
    start(0,1);
    a = ch_checked_decaps(PROFILE,&first,tape.input,len,tape.sk,S);
    assert(calls == (reached ? 2U : 0U));
    key_result(first.key,a);
    start(1,1);
    b = ch_checked_decaps(PROFILE,&next,tape.input,len,tape.sk,S);
    assert(calls == (reached ? 2U : 0U));
    key_result(next.key,b);
    assert(a == b && b == goal);
}

void sender_case(void)
{
    ch_packet first, next;
    int a, b, goal, reached;
    unsigned j;
    setup();
    reached = public_format() && sampled != CH_RANDOM;
    goal = reached && sampled == 1 && ephemeral_base && ephemeral_pad;
    start(0,0);
    a = ch_checked_encaps(PROFILE,&first,tape.pk,P,rng_slot,&tape);
    assert(calls == (reached ? 2U : 0U));
    key_result(first.key,a);
    start(1,0);
    b = ch_checked_encaps(PROFILE,&next,tape.pk,P,rng_slot,&tape);
    assert(calls == (reached ? 2U : 0U));
    key_result(next.key,b);
    assert(a == b && b == goal);
    for (j=0;j<CH_CT_MAX;++j) {
        assert(first.ct[j] == next.ct[j]);
        assert(first.ct[j] == (a && j<C ? tape.image[j] : 0));
    }
}

void honest_case(void)
{
    ch_packet sent;
    ch_shared received;
    int a, b;
    setup();
    /* Projection onto the successful helper contract, leaving each
     * admissible record unchanged. Also supplies a concrete witness. */
    valid = 1;
    if (!public_format()) {
        memset(tape.pk,0,P);
        tape.pk[P-1] = 1;
        ch_set(&tape.half,2);
    }
    if (N % 2) tape.sk[0] &= 15;
    assert(public_format() && private_format());
    parsed = sampled = 1;
    local_base = local_pad = ephemeral_base = ephemeral_pad = 1;
    start(0,0);
    a = ch_checked_encaps(PROFILE,&sent,tape.pk,P,rng_slot,&tape);
    assert(a == 1 && calls == 2);
    start(0,1);
    b = ch_checked_decaps(PROFILE,&received,sent.ct,C,tape.sk,S);
    assert(b == 1 && calls == 2);
    assert(same(sent.key,received.key,K));
    key_result(received.key,1);
}
