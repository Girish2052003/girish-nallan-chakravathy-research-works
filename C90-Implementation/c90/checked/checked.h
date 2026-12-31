/* Optional fixed-capacity C90 interface for Chord research exchanges.
 * Return 1 on success, 0 on any failure. A non-null output must be a
 * writable object of the declared type. Inputs, state, and outputs must
 * be disjoint. Never put unused capacity on the wire. See README.md. */
#ifndef CHORD_CHECKED_H
#define CHORD_CHECKED_H
#include "../chord.h"

typedef struct {
    unsigned char pk[CH_PK_MAX], sk[CH_SK_MAX];
} ch_keypair;

typedef struct {
    unsigned char ct[CH_CT_MAX], key[CH_KEY_BYTES];
} ch_packet;

typedef struct {
    unsigned char key[CH_KEY_BYTES];
} ch_shared;

int ch_checked_keygen(unsigned profile, ch_keypair *dst, ch_rng rng, void *state);
int ch_checked_encaps(unsigned profile, ch_packet *dst,
                      const unsigned char *pk, size_t pk_len,
                      ch_rng rng, void *state);
int ch_checked_decaps(unsigned profile, ch_shared *dst,
                      const unsigned char *ct, size_t ct_len,
                      const unsigned char *sk, size_t sk_len);
#endif
