/* Verification only. Test the C control flow with symbolic helper results. */
#include <assert.h>
#include "../../field.c"
#include "../../shake.h"

#if PROFILE == 128
#define N 75
#define P 65
#define C 250
#define S 438
#elif PROFILE == 192
#define N 104
#define P 97
#define C 374
#define S 665
#elif PROFILE == 256
#define N 131
#define P 129
#define C 498
#define S 894
#else
#error Missing profile
#endif
#define M (2*P)
#define R ((4*N+S+7)/8)
#define L ((S+7)/8)
#define K CH_KEY_BYTES
static int equal_bytes(const void *l, const void *r, size_t n)
{
    size_t i;
    unsigned diff;
    diff = 0;
    for (i=0;i<n;++i) {
        diff |= ((const unsigned char *)l)[i] ^ ((const unsigned char *)r)[i];
    }
    return diff == 0;
}
#define SAME(a,b,n) equal_bytes((a),(b),(n))
#define NUM(a,b) SAME(a,b,sizeof(ch_num))
typedef struct { ch_num x,y; } pair;
typedef struct { unsigned char v[M]; } msg;
typedef struct { unsigned char v[C]; } packet;
typedef struct { unsigned char v[P]; } publickey;
typedef struct { unsigned char v[R]; } coins;
typedef struct { unsigned char v[K]; } shared;
extern unsigned nondet_u(void);
extern int nondet_int(void);
extern unsigned char nondet_byte(void);
extern ch_num nondet_num(void);
extern msg nondet_msg(void);
extern packet nondet_packet(void);
extern publickey nondet_pk(void);
extern coins nondet_coins(void);
extern shared nondet_shared(void);
static ch_ctx ctx;
static msg encoding, bound, divided;
static packet chain[4];
static publickey pk;
static shared secret;
static coins g;
static ch_num point_value, mont, peer;
static pair m, padded;
static int mode, action, pad_status, validated;
static unsigned appends, pops, hashes, actions, pads, conversions, validations;

#define WRITING 1
#define PARSING 2
#define SAMPLING 3

static void setup(int op)
{
    unsigned i;
    mode = op;
    ctx.n = N;
    ctx.profile = PROFILE;
    ctx.salt_bits = S;
    assert(ch_get_sizes(PROFILE,&ctx.sizes) == CH_OK);
    assert(ctx.sizes.pk_bytes == P && ctx.sizes.ct_bytes == C && ctx.sizes.m_bytes == M);
    ctx.half = nondet_num();
    for (i=0;i<4;i++) chain[i] = nondet_packet();
    pk = nondet_pk();
    encoding = nondet_msg();
    bound = nondet_msg();
    divided = nondet_msg();
    g = nondet_coins();
    secret = nondet_shared();
    peer = nondet_num();
    point_value = nondet_num();
    mont = nondet_num();
    m.x = nondet_num();
    m.y = nondet_num();
    padded.x = nondet_num();
    padded.y = nondet_num();
    action = nondet_u() != 0;
    pad_status = nondet_u() != 0;
    validated = nondet_u() != 0;
}

/* Model the SHAKE call, checking every byte of the input frame. */
void ch_shake(unsigned char *out, size_t n, const unsigned char *in, size_t size)
{
    static const char domain[] = "SG-DIFRA/R18/Chord/v1";
    assert(mode == WRITING && hashes < 2 && size == 25+P+M);
    assert(sizeof domain == 22 && SAME(in,domain,22));
    assert(in[22] == PROFILE/256 && in[23] == PROFILE%256);
    assert(SAME(in+25,pk.v,P) && SAME(in+25+P,encoding.v,M));
    if (hashes == 0) {
        assert(in[24] == 'G' && n == R && appends == 1);
        memcpy(out,g.v,R);
    } else {
        assert(in[24] == 'H' && n == K && appends == 4);
        memcpy(out,secret.v,K);
    }
    hashes++;
}

/* Independently index the nibbles by their distance from the salt. */
static void check_tape(const signed char *e)
{
    unsigned i,j,word;
    for (i=0;i<N;i++) {
        j = S + (N-1-i)*4;
        word = g.v[R-1-j/8];
        if (j%8 > 4) word += 256U*g.v[R-2-j/8];
        assert(e[i] == (int)((word >> (j%8)) % 16U)-8);
    }
}
static int base_action(const ch_ctx *c, ch_num *out, const signed char *e)
{
    assert(c == &ctx && hashes == 1 && actions == 0 && pads == 0);
    check_tape(e);
    ++actions;
    *out = point_value;
    return action;
}
static int apply_pad(const ch_ctx *c, pair *body, const ch_num *u,
                     const signed char *e, int sender)
{
    assert(c == &ctx && sender && actions == 1 && pads == 0 && u == &peer);
    check_tape(e);
    assert(NUM(&body->x,&m.x) && NUM(&body->y,&m.y));
    *body = padded;
    ++pads;
    return pad_status;
}

static void bytes_of(const unsigned char *a, const ch_num *v)
{
    size_t i;
    for (i=0;i<P;++i) {
        assert(a[P-1-i] == (unsigned char)(v->v[8*i/CH_W] >> (8*i%CH_W)));
    }
}

static void append(const ch_ctx *c, unsigned char *a, size_t n, const ch_num *v)
{
    size_t i;
    assert(c == &ctx && appends < 4);
    if (appends == 0) {
        assert(n == M);
        for (i=0;i<P;++i) assert(!a[i]);

        if (mode == WRITING) {
            assert(NUM(v,&m.y));
            bytes_of(a+P,&m.x);
            memcpy(a,encoding.v,M);
        } else {
            assert(mode == SAMPLING && ch_zero(v));
            bytes_of(a+P,&ctx.half);
            memcpy(a,bound.v,M);
        }
    } else {
        assert(n == C && mode == WRITING && pads == 1);
        if (appends == 1) {
            assert(NUM(v,&point_value));
            for (i=0;i<C-L;++i) assert(!a[i]);
            assert(a[C-L] == (unsigned)g.v[R-L] % (1U << (S%8)));
            assert(SAME(a+C-L+1,g.v+R-L+1,L-1));
        } else if (appends == 2) {
            assert(NUM(v,&padded.x) && SAME(a,chain[1].v,C));
        } else {
            assert(NUM(v,&padded.y) && SAME(a,chain[2].v,C));
        }
        memcpy(a,chain[appends].v,C);
    }
    appends++;
}

/* Induction boundary for an arbitrary one of the 256 iterations. */
static msg previous, current, expected;
static unsigned iteration, was_found, draws, accepted;
static int response;
static unsigned char highmask;

static void at_head(unsigned char *dst, const unsigned char *b, size_t n,
                    unsigned mask, unsigned *found)
{
    size_t i;
    assert(n == M && mask == highmask && SAME(b,bound.v,M));
    assert(*found == 0);
    for (i=0;i<n;++i) assert(!dst[i]);
    if (iteration) {
        *found = was_found;
        if (was_found) memcpy(dst,previous.v,n);
    }
}
static int provider(void *state, unsigned char *a, size_t n)
{
    assert(state == &ctx && n == M && !draws);
    draws++;
    memcpy(a,current.v,n);
    return response;
}
static void pop(const ch_ctx *c, unsigned char *a, size_t n, ch_num *v)
{
    assert(c == &ctx);
    if (mode == PARSING) {
        assert(pops < 3 && n == C && SAME(a,chain[pops].v,C));
        *v = pops == 0 ? padded.y : (pops == 1 ? padded.x : point_value);
        memcpy(a,chain[pops+1].v,C);
    } else {
        assert(mode == SAMPLING && n == M && !pops);
        assert(response && draws == 1 && SAME(a,expected.v,M));
        *v = m.y;
        memcpy(a,divided.v,M);
    }
    pops++;
}
static void convert(const ch_ctx *c, ch_num *t, const ch_num *a)
{
    assert(c == &ctx && pops == 3 && !conversions && NUM(a,&point_value));
    *t = mont;
    conversions++;
}
static int valid(const ch_ctx *c, const ch_num *a)
{
    assert(c == &ctx && conversions == 1 && !validations && NUM(a,&mont));
    validations++;
    return validated;
}
static void wipe(void *ptr, size_t n)
{
    memset(ptr,0,n);
}

#define SELECTION
#include "frame.inc"
#undef SELECTION
#define ch_valid valid
#define ch_mont convert
#define ch_clear wipe
#define OPERATIONS
#include "frame.inc"

void write_case(void)
{
    packet out;
    shared key;
    int r;
    setup(WRITING);
    r = encrypt(&ctx,out.v,key.v,pk.v,&peer,&m);
    assert(r == (action && pad_status));
    assert(actions == 1 && pads == 1 && hashes == 2 && appends == 4);
    assert(SAME(out.v,chain[3].v,C) && SAME(key.v,secret.v,K));
}
void parse_case(void)
{
    pair body;
    ch_num v;
    int r, canonical;
    unsigned i;
    setup(PARSING);
    canonical = 1;
    for (i=0;i<C-L;i++) if (chain[3].v[i]) canonical = 0;
    if (chain[3].v[C-L] >= (1U << (S%8))) canonical = 0;
    r = unpack(&ctx,chain[0].v,&v,&body);
    assert(pops == 3 && conversions == (unsigned)canonical && validations == conversions);
    assert(r == (canonical && validated));
    assert(NUM(&v,&point_value) && NUM(&body.x,&padded.x) && NUM(&body.y,&padded.y));
}
void sample_case(void)
{
    pair result;
    ch_num x;
    int r;
    unsigned t;
    unsigned same,i;
    msg masked;
    setup(SAMPLING);
    iteration = nondet_u() % 256U;
    was_found = iteration && nondet_u();
    previous = nondet_msg();
    current = nondet_msg();
    response = nondet_int();
    highmask = 0;
    t = bound.v[0];
    while (t) {
        highmask = (unsigned char)(highmask*2U+1U);
        t /= 2;
    }
    masked = current;
    masked.v[0] &= highmask;
    same = 1;
    accepted = 0;
    for (i=0;i<M;i++) {
        accepted |= same & (masked.v[i] < bound.v[i]);
        same &= (masked.v[i] == bound.v[i]);
    }
    if (was_found) expected = previous;
    else if (accepted) expected = masked;
    else memset(expected.v,0,M);
    r = draw_message(&ctx,&result,provider,&ctx);
    assert(appends == 1 && draws == 1);
    if (!response) {
        assert(!pops && r == CH_RANDOM);
    } else {
        ch_read(&x,divided.v+P,P);
        assert(pops == 1 && r == (was_found || accepted));
        assert(NUM(&result.x,&x) && NUM(&result.y,&m.y));
    }
}
void select_case(void)
{
    msg raw, limit, prior, out;
    unsigned found, eligible_ref, same, take, i, mask;
    raw = nondet_msg();
    limit = nondet_msg();
    prior = nondet_msg();
    out = prior;
    mask = nondet_byte();
    raw.v[0] &= (unsigned char)mask;
    found = nondet_u() != 0;
    eligible_ref = 0;
    same = 1;
    for (i=0;i<M;i++) {
        eligible_ref |= same & (raw.v[i] < limit.v[i]);
        same &= (raw.v[i] == limit.v[i]);
    }
    take = below(raw.v,limit.v,M);
    assert(take == eligible_ref);
    pick(out.v,raw.v,M,take & (1U-found));
    for (i=0;i<M;i++)
        assert(out.v[i] == ((eligible_ref && !found) ? raw.v[i] : prior.v[i]));
}
