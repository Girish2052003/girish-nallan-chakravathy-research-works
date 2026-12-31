/* Verification only. Use with CBMC. The implementation and size lookup
 * below come from the shipping C sources. */
#include <assert.h>
#include "tape.h"
#define ch_clear core_clear
#include "../field.c"
#undef ch_clear
#include "tape.c"

extern size_t nondet_size(void);
extern unsigned nondet_unsigned(void);
extern unsigned char nondet_byte(void);

static size_t expected(unsigned p, int send)
{
    if (p == 128) return send ? 33280U : 76U;
    if (p == 192) return send ? 49664U : 104U;
    if (p == 256) return send ? 66048UL : 132U;
    return 0;
}

void sizes(void)
{
    unsigned p = nondet_unsigned();
    assert(ch_tape_keygen_bytes(p) == expected(p, 0));
    assert(ch_tape_encaps_bytes(p) == expected(p, 1));
}

/* One arbitrary cursor step including all unsuccessful widths.  The
 * current slice is embedded in an array of the largest allowed length. */
void read_step(void)
{
    unsigned char src[66048], dst[CH_M_MAX];
    ch_cursor r;
    size_t off, count, n, width, j;
    unsigned char before, given;
    int ok;
    off = nondet_size();
    count = nondet_size();
    width = nondet_size();
    n = nondet_size();
    j = nondet_size();
    __CPROVER_assume(off <= sizeof src && count <= sizeof src - off);
    __CPROVER_assume(width <= sizeof dst && j < sizeof dst);
    before = nondet_byte();
    given = nondet_byte();
    dst[j] = before;
    if (j < count) src[off+j] = given;
    r.next = src+off;
    r.left = count;
    r.width = width;
    ok = tape_read(&r, dst, n);
    assert(ok == (n && n == width && n <= count));
    assert(r.width == width);
    assert(r.left == (ok ? count-n : count));
    assert(r.next == src + off + (ok ? n : 0));
    assert(dst[j] == (ok && j < n ? given : before));
    if (j < count) assert(src[off+j] == given);
}

/* Algebraic cursor invariant, including the final and exhausted states. */
void position(void)
{
    unsigned p = nondet_unsigned(), i = nondet_unsigned();
    int send = (int)(nondet_unsigned() & 1U);
    size_t total = expected(p, send), blocks = send ? 256U : 2U;
    size_t width = total / blocks;
    size_t left, pos;
    __CPROVER_assume(total != 0 && i <= blocks);
    pos = i * width;
    left = total - pos;
    assert(width > 0 && width <= CH_M_MAX);
    assert(width * blocks == total && pos <= total);
    assert((width <= left) == (i < blocks));
    if (i < blocks) {
        assert(pos+width == (i+1)*width);
        assert(left-width == (blocks-i-1)*width);
        assert(pos+width <= total);
        assert((left == width) == (i+1 == blocks));
    } else assert(left == 0);
}

/* The forwarded call is arbitrary within the checked API's output
 * contract. Monitor one arbitrary byte. Erasing a tape is a monitored
 * call, with the wipe loop checked separately on byte spans. */
static unsigned char tape[66049], pk[CH_PK_MAX];
static ch_keypair a;
static ch_packet b;
static unsigned p, calls, erases, cursor_erases, clears;
static size_t n, observed, residue, plen;
static int sending, status;
static unsigned char *obj;
static const unsigned char *input;

void ch_clear(void *dst, size_t length)
{
    assert(__CPROVER_w_ok(dst, length));
    if (dst == tape) {
        assert(length == n);
        ++erases;
    } else if (dst == obj) {
        assert(length == (sending ? sizeof b : sizeof a));
        obj[observed] = 0;
        ++clears;
    } else {
        assert(length == sizeof(ch_cursor));
        ++cursor_erases;
    }
}

static int checked(unsigned profile, void *out, ch_rng fn, void *state, int enc)
{
    ch_cursor *r = (ch_cursor *)state;
    assert(out == obj && fn == tape_read && p == profile && enc == sending);
    assert(r->next == tape && r->left == n && n == expected(profile, enc) && n > 0);
    assert(r->width == n / (enc ? 256U : 2U));
    ++calls;
    r->left = residue;
    obj[observed] = status ? 17 : 0;
    return status;
}

int ch_checked_keygen(unsigned profile, ch_keypair *dst, ch_rng fn, void *state)
{
    return checked(profile, dst, fn, state, 0);
}

int ch_checked_encaps(unsigned profile, ch_packet *dst,
                      const unsigned char *key, size_t len, ch_rng fn, void *state)
{
    assert(key == input && len == plen);
    return checked(profile, dst, fn, state, 1);
}

static void dispatch(int send)
{
    int have, present, run, ok;
    unsigned char *source;
    p = nondet_unsigned();
    n = nondet_size();
    plen = nondet_size();
    residue = nondet_size();
    observed = nondet_size();
    have = (int)(nondet_unsigned() & 1U);
    present = (int)(nondet_unsigned() & 1U);
    source = have ? tape : NULL;
    input = (nondet_unsigned() & 1U) ? pk : NULL;
    sending = send;
    obj = send ? (unsigned char *)&b : (unsigned char *)&a;
    __CPROVER_assume(!have || n <= sizeof tape);
    __CPROVER_assume(observed < (send ? sizeof b : sizeof a));
    obj[observed] = 31;
    status = (int)(nondet_unsigned() & 1U);
    run = present && have && n && n == expected(p, send);
    if (send) ok = ch_tape_encaps(p, present ? &b : NULL, input, plen, source, n);
    else ok = ch_tape_keygen(p, present ? &a : NULL, source, n);
    assert(calls == (unsigned)run && erases == (unsigned)have);
    assert(cursor_erases == (unsigned)run);
    assert(clears == (unsigned)(present && (!run || residue != 0)));
    assert(ok == (run && status && residue == 0));
    assert(obj[observed] == (!present ? 31 : ok ? 17 : 0));
}

void keygen(void) { dispatch(0); }
void encaps(void) { dispatch(1); }
