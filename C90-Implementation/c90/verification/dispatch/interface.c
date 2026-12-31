/* Verification only. Procedures in dispatch.inc come directly from chord.c.
 * Each nontrivial callee at the boundary can supply arbitrary result bytes
 * and any status in its interface. State is private to the harness. */
#include <assert.h>
#include "../../field.c"
#if PROFILE == 128
#define P 65
#define S 38
#define C 250
#define N 75
#elif PROFILE == 192
#define P 97
#define S 52
#define C 374
#define N 104
#elif PROFILE == 256
#define P 129
#define S 66
#define C 498
#define N 131
#else
#error Missing profile
#endif
#define K CH_KEY_BYTES
typedef struct { ch_num x, y; } pair;
typedef struct {
    unsigned char pk[2][P], sk[2][S], ct[C], reencrypted[C], key[K];
} bytes;
extern bytes nondet_bytes(void);
extern unsigned nondet_unsigned(void);
extern int nondet_int(void);
extern size_t nondet_size(void);
extern ch_num nondet_num(void);
static bytes tape;
static unsigned draws, bases;
static int ok[2], rng_status[2], pad_done, enc_done, parsed, sample, validator;
static ch_num half;

static int init(ch_ctx *ctx, unsigned profile)
{
    assert(profile == PROFILE);
    memset(ctx,0,sizeof *ctx);
    ctx->n = N;
    ctx->half = half;
    return ch_get_sizes(profile,&ctx->sizes) == CH_OK;
}
static void clear(void *ptr, size_t n)
{
    memset(ptr,0,n);
}
static int read_key_tape(void *state, unsigned char *buf, size_t n)
{
    unsigned i;
    assert(n == S && draws < 2 && state == &tape);
    i = draws++;
    memcpy(buf,tape.sk[i],S);
    return rng_status[i];
}
static int base_action(const ch_ctx *ctx, ch_num *out, const signed char *e)
{
    unsigned i;
    (void)ctx;
    (void)e;
    assert(bases < 2);
    i = bases++;
    ch_read(out,tape.pk[i],P);
    return ok[i];
}
static void mont(const ch_ctx *ctx, ch_num *out, const ch_num *in)
{
    (void)ctx;
    (void)in;
    *out = nondet_num();
}
static int validate(const ch_ctx *ctx, const ch_num *a)
{
    (void)ctx;
    (void)a;
    return validator;
}
static int draw_message(const ch_ctx *ctx, pair *m, ch_rng rng, void *state)
{
    (void)ctx;
    assert(rng == read_key_tape && state == &tape);
    m->x = nondet_num();
    m->y = nondet_num();
    return sample;
}
static int unpack(const ch_ctx *ctx, const unsigned char *ct, ch_num *v, pair *m)
{
    (void)ctx;
    (void)ct;
    *v = nondet_num();
    m->x = nondet_num();
    m->y = nondet_num();
    return parsed;
}
static int apply_pad(const ch_ctx *ctx, pair *body, const ch_num *peer,
                     const signed char *e, int sender)
{
    (void)ctx;
    (void)peer;
    (void)e;
    assert(sender == 0);
    body->x = nondet_num();
    body->y = nondet_num();
    return pad_done;
}
static int encrypt(const ch_ctx *ctx, unsigned char *ct, unsigned char *key,
                   const unsigned char *pk, const ch_num *u, const pair *m)
{
    (void)ctx;
    (void)pk;
    (void)u;
    (void)m;
    memcpy(ct,tape.reencrypted,C);
    memcpy(key,tape.key,K);
    return enc_done;
}

#define ch_clear clear
#define ch_init init
#define ch_mont mont
#define ch_valid validate
#include "dispatch.inc"

static void init_inputs(void)
{
    tape = nondet_bytes();
    half = nondet_num();
    ok[0] = nondet_unsigned() != 0;
    ok[1] = nondet_unsigned() != 0;
    rng_status[0] = nondet_int();
    rng_status[1] = nondet_int();
    pad_done = nondet_unsigned() != 0;
    enc_done = nondet_unsigned() != 0;
    parsed = nondet_unsigned() != 0;
    sample = nondet_unsigned() ? CH_RANDOM : (nondet_unsigned() != 0);
    validator = nondet_unsigned() != 0;
    draws = bases = 0;
}
static int zero_pk(const unsigned char *pk)
{
    unsigned i;
    int zero;
    zero = 1;
    for (i=0;i<P;++i) zero = zero && pk[i] == 0;
    return zero;
}

void generate_case(void)
{
    bytes initial;
    size_t i;
    unsigned sel;
    int r, expected;
    unsigned char want;
    init_inputs();
    initial = nondet_bytes();
    r = ch_keygen(PROFILE,initial.pk[0],P,initial.sk[0],S,read_key_tape,&tape);
    assert(draws == (rng_status[0] ? 2U : 1U));
    assert(bases == (rng_status[0] ? (rng_status[1] ? 2U : 1U) : 0U));
    sel = (unsigned)zero_pk(tape.pk[0]);
    if (!rng_status[0] || !rng_status[1]) expected = CH_RANDOM;
    else if (!ok[0] || (sel && !ok[1])) expected = CH_INTERNAL;
    else if (sel && zero_pk(tape.pk[1])) expected = CH_RETRY;
    else expected = CH_OK;
    assert(r == expected);
    i = nondet_size();
    if (i < P) assert(initial.pk[0][i] == (r ? 0 : tape.pk[sel][i]));
    if (i < S) {
        want = r ? 0 : tape.sk[sel][i];
        if ((N%2) && i == 0) want %= 16;
        assert(initial.sk[0][i] == want);
    }
}

void send_case(void)
{
    bytes initial;
    size_t i;
    int r, expected;
    ch_num u;
    init_inputs();
    initial = nondet_bytes();
    r = ch_encaps(PROFILE,initial.ct,C,initial.key,K,tape.pk[0],P,read_key_tape,&tape);
    ch_read(&u,tape.pk[0],P);
    if (zero_pk(tape.pk[0]) || ch_cmp(&u,&half) >= 0 || !validator)
        expected = CH_INVALID;
    else if (sample == CH_RANDOM) expected = CH_RANDOM;
    else if (!sample) expected = CH_RETRY;
    else if (!enc_done) expected = CH_INTERNAL;
    else expected = CH_OK;
    assert(r == expected);
    i = nondet_size();
    if (i < C) assert(initial.ct[i] == (r ? 0 : tape.reencrypted[i]));
    if (i < K) assert(initial.key[i] == (r ? 0 : tape.key[i]));
}

void receive_case(void)
{
    bytes initial;
    int r, expected;
    size_t i, n;
    init_inputs();
    initial = nondet_bytes();
    n = nondet_size();
    r = ch_decaps(PROFILE,initial.key,K,tape.ct,n,tape.sk[0],S);
    if (n != C || !parsed) expected = CH_REJECT;
    else if (((N%2) && tape.sk[0][0] >= 16) || (ok[0] && zero_pk(tape.pk[0])))
        expected = CH_INVALID;
    else if (!ok[0] || !pad_done || !enc_done) expected = CH_INTERNAL;
    else if (memcmp(tape.ct,tape.reencrypted,C)) expected = CH_REJECT;
    else expected = CH_OK;
    assert(r == expected);
    assert(bases == (unsigned)(n == C && parsed));
    i = nondet_size();
    if (i < K) assert(initial.key[i] == (expected == CH_OK ? tape.key[i] : 0));
}
