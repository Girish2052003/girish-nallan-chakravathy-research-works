/* SG-DIFRA Chord KEM v1. Bounded C90 research build.
 * Experimental. No security level, constant-time guarantee or deployment approval.
 * Supply disjoint live objects of the stated sizes, with initialized inputs.
 * The provider must fill the requested output on success and return nonzero.
 * A zero return signals failure, including a partial read. */
#ifndef CHORD_H
#define CHORD_H
#include <stddef.h>

#define CH_PK_MAX 129
#define CH_SK_MAX 66
#define CH_CT_MAX 498
#define CH_M_MAX 258
#define CH_G_MAX 178
#define CH_KEY_BYTES 32

#define CH_OK 0
#define CH_INVALID (-1)
#define CH_RANDOM (-2)
#define CH_REJECT (-3)
#define CH_INTERNAL (-4)
#define CH_RETRY (-5)

typedef struct {
    size_t pk_bytes, sk_bytes, ct_bytes, m_bytes;
} ch_sizes;
typedef int (*ch_rng)(void *state, unsigned char *out, size_t len);

int ch_get_sizes(unsigned profile, ch_sizes *sizes);
void ch_clear(void *p, size_t len);
int ch_keygen(unsigned profile, unsigned char *pk, size_t pk_len,
              unsigned char *sk, size_t sk_len, ch_rng rng, void *state);
int ch_encaps(unsigned profile, unsigned char *ct, size_t ct_len,
              unsigned char *key, size_t key_len,
              const unsigned char *pk, size_t pk_len, ch_rng rng, void *state);
int ch_decaps(unsigned profile, unsigned char *key, size_t key_len,
              const unsigned char *ct, size_t ct_len,
              const unsigned char *sk, size_t sk_len);
#endif
