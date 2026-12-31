/* Executable cross-check for the two pinned field.o files.
 * Profile contexts contain public parameters only. */
#include "internal.h"
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#define CHECK(name, count) typedef char offset_##name[ \
    offsetof(ch_ctx, name) == 576 + (count) * sizeof(ch_num) ? 1 : -1]
CHECK(order, 1);
CHECK(half, 2);
CHECK(one, 3);
CHECK(two, 4);
CHECK(rr, 5);
CHECK(factor, 6);

int main(void)
{
    size_t i;
    unsigned tag;
    ch_ctx context;
    const unsigned char *raw;

    raw = (const unsigned char *)&context;
    for (tag = 128; tag <= 256; tag += 64) {
        memset(&context, 0xa5, sizeof context);
        if (ch_init(&context, tag) != 1)
            return 1;
        printf("%u %u ", tag, ch_bits(&context.p));
        for (i = 0; i < sizeof context; ++i)
            printf("%02x", (unsigned)raw[i]);
        putchar('\n');
    }
    return ferror(stdout) ? 1 : 0;
}
