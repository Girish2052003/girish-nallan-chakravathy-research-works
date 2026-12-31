/* Pre-filled entropy for the checked Chord research API.
 * Every non-null tape is consumed and cleared, including on an error.
 * Supply exactly the computed number of fresh independent uniform bytes.
 * Each non-null tape must be writable for its declared length. Inputs,
 * outputs and tapes must be live and disjoint. Never reuse tape contents. */
#ifndef CHORD_TAPE_H
#define CHORD_TAPE_H
#include "../checked/checked.h"

/* Size queries return zero on unsupported profiles or size overflow. */
size_t ch_tape_keygen_bytes(unsigned profile);
size_t ch_tape_encaps_bytes(unsigned profile);

/* Return one for success, zero for failure. Use ch_checked_decaps to receive. */
int ch_tape_keygen(unsigned profile, ch_keypair *dst,
                   unsigned char *tape, size_t length);
int ch_tape_encaps(unsigned profile, ch_packet *dst,
                   const unsigned char *pk, size_t pk_len,
                   unsigned char *tape, size_t length);
#endif
