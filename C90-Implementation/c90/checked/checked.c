/* Optional failure handling for the bounded C90 research API. */
#include "checked.h"

/* Process the entire output, including any padding. The initial clear in
 * each operation makes every byte readable even after a partial write. */
static int finish(void *dst, size_t len, int status)
{
    volatile unsigned char *p;
    unsigned ok;
    unsigned char mask;
    p = (volatile unsigned char *)dst;
    ok = (unsigned)(status == CH_OK);
    mask = (unsigned char)(0U - ok);
    while (len != 0) {
        *p = (unsigned char)(*p & mask);
        ++p;
        --len;
    }
    return (int)ok;
}

int ch_checked_keygen(unsigned profile, ch_keypair *dst, ch_rng rng, void *state)
{
    ch_sizes s;
    int status;
    if (!dst) return 0;
    ch_clear(dst, sizeof *dst);
    if (!rng || ch_get_sizes(profile, &s) != CH_OK) return 0;
    status = ch_keygen(profile, dst->pk, s.pk_bytes, dst->sk, s.sk_bytes,
                       rng, state);
    return finish(dst, sizeof *dst, status);
}

int ch_checked_encaps(unsigned profile, ch_packet *dst,
                      const unsigned char *pk, size_t pk_len,
                      ch_rng rng, void *state)
{
    ch_sizes s;
    int status;
    if (!dst) return 0;
    ch_clear(dst, sizeof *dst);
    if (!pk || !rng || ch_get_sizes(profile, &s) != CH_OK ||
        pk_len != s.pk_bytes) return 0;
    status = ch_encaps(profile, dst->ct, s.ct_bytes, dst->key, CH_KEY_BYTES,
                       pk, pk_len, rng, state);
    return finish(dst, sizeof *dst, status);
}

int ch_checked_decaps(unsigned profile, ch_shared *dst,
                      const unsigned char *ct, size_t ct_len,
                      const unsigned char *sk, size_t sk_len)
{
    ch_sizes s;
    int status;
    if (!dst) return 0;
    ch_clear(dst, sizeof *dst);
    if (!ct || !sk || ch_get_sizes(profile, &s) != CH_OK ||
        ct_len != s.ct_bytes || sk_len != s.sk_bytes) return 0;
    status = ch_decaps(profile, dst->key, CH_KEY_BYTES, ct, ct_len, sk, sk_len);
    return finish(dst, sizeof *dst, status);
}
