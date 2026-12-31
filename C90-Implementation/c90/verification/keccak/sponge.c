/* Verification only. Replace the permutation at its two call sites by
 * a relation that checks its input and supplies arbitrary result bytes. */
#include <assert.h>

typedef struct {
    unsigned char input[IN_BYTES ? IN_BYTES : 1];
    unsigned char fresh[5][200];
} transcript;
extern transcript nondet_transcript(void);
static transcript tr;
static unsigned calls;

#include "sponge.inc"

static void observe(lane *state)
{
    unsigned full, tail, j, b;
    unsigned long half;
    unsigned char expected;
    full = IN_BYTES / 136U;
    tail = IN_BYTES % 136U;
    assert(calls < 5);
    for (j = 0; j < 200; ++j) {
        expected = calls ? tr.fresh[calls-1][j] : 0;
        if (j < 136) {
            if (calls < full || (calls == full && j < tail))
                expected ^= tr.input[136*calls+j];
            if (calls == full && j == tail) expected ^= 0x1fU;
            if (calls == full && j == 135) expected ^= 0x80U;
        }
        half = j%8 < 4 ? state[j/8].lo : state[j/8].hi;
        assert(half <= 0xffffffffUL);
        assert((unsigned char)(half >> (8*(j%4))) == expected);
    }
    for (j = 0; j < 25; ++j) {
        state[j].lo = state[j].hi = 0;
        for (b = 0; b < 4; ++b) {
            state[j].lo |= (unsigned long)tr.fresh[calls][8*j+b] << (8*b);
            state[j].hi |= (unsigned long)tr.fresh[calls][8*j+b+4] << (8*b);
        }
    }
    ++calls;
}

int main(void)
{
    unsigned char out[OUT_BYTES ? OUT_BYTES : 1];
    unsigned i;
    tr = nondet_transcript();
    calls = 0;
    ch_shake(out,OUT_BYTES,tr.input,IN_BYTES);
    assert(calls == IN_BYTES/136U + (OUT_BYTES+135U)/136U);
    for (i = 0; i < OUT_BYTES; ++i)
        assert(out[i] == tr.fresh[IN_BYTES/136U + i/136][i%136]);
    return 0;
}
