#ifndef CHORD_SHAKE_H
#define CHORD_SHAKE_H
#include <stddef.h>

void ch_shake(unsigned char *out, size_t out_len,
              const unsigned char *in, size_t in_len);
#endif
