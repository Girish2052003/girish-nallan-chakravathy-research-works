/* One SHAKE256 call per public batch. This parameter is not key material.
 * Given a field of bit length t, mask to t-1 bits so every value fits.
 * Replace 0 and 1 by 2. Thus 2 <= r < p-1 on the supported profiles. */
#include "internal.h"
#include "shake.h"
#include <string.h>

void ch_param(const ch_ctx *c, ch_num *r, const ch_num *a, unsigned step)
{
    /* ASCII Chord/pair/v1, zero, profile, coefficient, batch number */
    static const unsigned char prefix[] = {
        67,104,111,114,100,47,112,97,105,114,47,118,49,0
    };
    unsigned char frame[sizeof prefix + 2 + CH_PK_MAX + 2];
    unsigned char raw[CH_PK_MAX];
    size_t off, len;
    unsigned bits;
    ch_num t;

    memcpy(frame, prefix, sizeof prefix);
    off = sizeof prefix;
    frame[off++] = (unsigned char)(c->profile >> 8);
    frame[off++] = (unsigned char)c->profile;
    bits = ch_bits(&c->p);
    len = (bits + 7) / 8;
    ch_norm(c, &t, a);
    ch_write(frame + off, len, &t);
    off += len;
    frame[off++] = (unsigned char)(step >> 8);
    frame[off++] = (unsigned char)step;
    ch_shake(raw, len, frame, off);
    raw[0] &= (unsigned char)(255U >> (len * 8 + 1 - bits));
    ch_read(r, raw, len);
    ch_set(&t, 2);
    ch_select(r, &t, ch_lt(r, &t));
    ch_mont(c, r, r);
    ch_clear(&t, sizeof t);
    ch_clear(frame, sizeof frame);
    ch_clear(raw, sizeof raw);
}
