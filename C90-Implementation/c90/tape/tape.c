/* No allocation, RNG, or persistent state. The caller supplies the entropy. */
#include "tape.h"
#include <string.h>

typedef struct {
    const unsigned char *next;
    size_t left, width;
} ch_cursor;

size_t ch_tape_keygen_bytes(unsigned profile)
{
    ch_sizes s;
    if (ch_get_sizes(profile, &s) != CH_OK) return 0;
    if (s.sk_bytes > (size_t)-1 / 2U) return 0;
    return s.sk_bytes * 2U;
}

size_t ch_tape_encaps_bytes(unsigned profile)
{
    ch_sizes s;
    if (ch_get_sizes(profile, &s) != CH_OK) return 0;
    if (s.m_bytes > (size_t)-1 / 256U) return 0;
    return s.m_bytes * 256U;
}

static int tape_read(void *state, unsigned char *out, size_t n)
{
    ch_cursor *cursor = (ch_cursor *)state;
    if (!n || n != cursor->width || n > cursor->left) return 0;
    memcpy(out, cursor->next, n);
    cursor->next += n;
    cursor->left -= n;
    return 1;
}

int ch_tape_keygen(unsigned profile, ch_keypair *dst,
                   unsigned char *tape, size_t length)
{
    ch_cursor cursor;
    int ok;
    ok = 0;
    if (dst && tape && length && length == ch_tape_keygen_bytes(profile)) {
        cursor.next = tape;
        cursor.left = length;
        cursor.width = length / 2U;
        ok = ch_checked_keygen(profile, dst, tape_read, &cursor);
        if (cursor.left) {
            ch_clear(dst, sizeof *dst);
            ok = 0;
        }
        ch_clear(&cursor, sizeof cursor);
    } else if (dst) {
        ch_clear(dst, sizeof *dst);
    }
    if (tape) ch_clear(tape, length);
    return ok;
}

int ch_tape_encaps(unsigned profile, ch_packet *dst,
                   const unsigned char *pk, size_t pk_len,
                   unsigned char *tape, size_t length)
{
    ch_cursor cursor;
    int ok;
    ok = 0;
    if (dst && tape && length && length == ch_tape_encaps_bytes(profile)) {
        cursor.next = tape;
        cursor.left = length;
        cursor.width = length / 256U;
        ok = ch_checked_encaps(profile, dst, pk, pk_len, tape_read, &cursor);
        if (cursor.left) {
            ch_clear(dst, sizeof *dst);
            ok = 0;
        }
        ch_clear(&cursor, sizeof cursor);
    } else if (dst) {
        ch_clear(dst, sizeof *dst);
    }
    if (tape) ch_clear(tape, length);
    return ok;
}
