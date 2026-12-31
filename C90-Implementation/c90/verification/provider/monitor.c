/* Verification harness. Only the provider and decision paths are concrete. */
#include <assert.h>
#include <string.h>
#include "internal.h"
#include "tape.h"

#if PROFILE == 128
#define SK 38
#define PK 65
#define M 130
#define N 75
#elif PROFILE == 192
#define SK 52
#define PK 97
#define M 194
#define N 104
#elif PROFILE == 256
#define SK 66
#define PK 129
#define M 258
#define N 131
#else
#error "Choose a production profile"
#endif

typedef struct { ch_num x,y; } pair;
extern unsigned nondet_unsigned(void);
extern unsigned char nondet_byte(void);
static unsigned char tape[256UL*M];
static unsigned char pk[PK];
static ch_keypair keys;
static ch_packet packet;
static unsigned draws, rows, wipes, examined, calls, seen;
static size_t width;
static unsigned char *current;
static int accepted, succeeded, eligible, works, first, second, nonzero;
static int bit(void) { return (int)(nondet_unsigned() & 1U); }

/* Check the actual arguments to the live reader's memcpy. */
static void observe(unsigned char *dst, const unsigned char *src, size_t n,
                    size_t left, size_t stride)
{
    assert(draws == examined && draws < rows);
    assert(n == width && stride == width);
    assert(src == tape + width*draws);
    assert(left == (rows-draws)*width);
    assert(__CPROVER_r_ok(src,n) && __CPROVER_w_ok(dst,n));
    current = dst;
    ++draws;
}

static void consume(const unsigned char *a, size_t n)
{
    assert(draws == examined + 1U && a == current && n == width);
    ++examined;
}

/* Data-independent observers. Size lookup is the real C code. */
int ch_init(ch_ctx *c, unsigned p)
{
    assert(p == PROFILE);
    c->n = N;
    return ch_get_sizes(p,&c->sizes) == CH_OK;
}

void ch_clear(void *dst, size_t n)
{
    assert(__CPROVER_w_ok(dst,n));
    if (dst == tape) {
        assert(n == width*rows);
        ++wipes;
    }
}

static void exponents(const ch_ctx *c, signed char *e, const unsigned char *a,
                      size_t n, unsigned off)
{
    assert(rows == 2 && off == 0 && c->n == N);
    consume(a,n);
}

static int base_action(const ch_ctx *c, ch_num *u, const signed char *e)
{
    ++calls;
    assert(calls == draws && calls <= 2);
    return calls == 1 ? works : second;
}

int ch_zero(const ch_num *a)
{
    if (rows == 2) {
        assert(calls > 0 && calls <= 2);
        return !(calls == 1 ? first : nonzero);
    }
    return bit();
}

int ch_cmp(const ch_num *a, const ch_num *b) { return (int)(nondet_unsigned()%3U)-1; }
void ch_mont(const ch_ctx *c, ch_num *r, const ch_num *a) {}
void ch_set(ch_num *a, unsigned x) {}
void ch_read(ch_num *a, const unsigned char *in, size_t len) {}
void ch_write(unsigned char *out, size_t len, const ch_num *a) {}
int ch_valid(const ch_ctx *c, const ch_num *a)
{
    accepted = bit();
    return accepted;
}

static void append(const ch_ctx *c, unsigned char *acc, size_t n,
                   const ch_num *v)
{
    assert(n == M);
    acc[0] = nondet_byte();
}

static unsigned below(const unsigned char *a, const unsigned char *b, size_t n)
{
    unsigned v;
    assert(rows == 256);
    consume(a,n);
    v = (unsigned)bit();
    if (v && !eligible) eligible = (int)draws;
    return v;
}

static void pick(unsigned char *dst, const unsigned char *src, size_t n,
                 unsigned v)
{
    if (rows == 256) {
        assert(src == current && n == width);
        assert(v == (unsigned)(eligible == (int)draws));
        seen += v;
    }
}

static void keep(unsigned char *dst, size_t n, unsigned b) {}
static void pop(const ch_ctx *c, unsigned char *a, size_t n, ch_num *v)
{
    assert(examined == 256 && n == M);
}

static int encrypt(const ch_ctx *c, unsigned char *ct, unsigned char *key,
                   const unsigned char *pub, const ch_num *u, const pair *m)
{
    ++calls;
    assert(draws == 256 && calls == 1 && accepted);
    return succeeded;
}

#include "selected.c"

void generation(void)
{
    int ok;
    rows = 2;
    width = SK;
    works = bit();
    first = bit();
    second = bit();
    nonzero = bit();
    __CPROVER_havoc_object(&tape);
    __CPROVER_havoc_object(&keys);
    ok = ch_tape_keygen(PROFILE,&keys,tape,2U*SK);
    assert(ok == (works && (first || (second && nonzero))));
    assert(wipes == 1 && examined == 2 && draws == 2 && calls == 2);
}

void sending(void)
{
    int ok;
    rows = 256;
    width = M;
    succeeded = bit();
    __CPROVER_havoc_object(&tape);
    __CPROVER_havoc_object(&pk);
    __CPROVER_havoc_object(&packet);
    ok = ch_tape_encaps(PROFILE,&packet,pk,PK,tape,sizeof tape);
    assert(ok == (accepted && eligible && succeeded));
    assert(wipes == 1 && examined == draws);
    assert(draws == (accepted ? 256U : 0U));
    assert(calls == (unsigned)accepted && seen == (unsigned)(eligible != 0));
}
