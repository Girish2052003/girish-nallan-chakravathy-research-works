/* C90 driver for exact append and pop, including their original calls
 * into field.c. Input and output are fixed-length binary records. */
#include <stdio.h>
#include <stdlib.h>
#include "field.c"
#include "append.inc"
#include "pop.inc"

static int emit(const unsigned char *p, size_t n)
{
    return fwrite(p, 1, n, stdout) == n;
}

static int guards(const unsigned char *p, size_t n)
{
    return p[0] == 0x5a && p[n+1] == 0xa5;
}

int main(int argc, char **argv)
{
    ch_ctx ctx;
    ch_num v, rem;
    unsigned char raw[CH_CT_MAX+2], result[CH_CT_MAX+2], bytes[CH_PK_MAX];
    size_t i, n, m, got;
    if (argc != 3 || !ch_init(&ctx, (unsigned)atoi(argv[1])))
        return EXIT_FAILURE;
    n = atoi(argv[2]) ? ctx.sizes.ct_bytes : ctx.sizes.m_bytes;
    m = ctx.sizes.pk_bytes;
    if (m > CH_PK_MAX || n > CH_CT_MAX || n < m) return EXIT_FAILURE;
    raw[0] = 0x5a;
    raw[n+1] = 0xa5;
    for (;;) {
        got = fread(raw+1, 1, n, stdin);
        if (!got && feof(stdin)) break;
        if (got != n || fread(bytes, 1, m, stdin) != m) return EXIT_FAILURE;
        ch_read(&v, bytes, m);
        for (i = 0; i < n+2; ++i) result[i] = raw[i];
        append(&ctx, result+1, n, &v);
        if (!guards(result, n) || !emit(result+1, n)) return EXIT_FAILURE;
        pop(&ctx, result+1, n, &rem);
        ch_write(bytes, m, &rem);
        if (!guards(result, n) || !emit(result+1, n) || !emit(bytes, m))
            return EXIT_FAILURE;
        pop(&ctx, raw+1, n, &rem);
        ch_write(bytes, m, &rem);
        if (!guards(raw, n) || !emit(raw+1, n) || !emit(bytes, m))
            return EXIT_FAILURE;
    }
    return ferror(stdin) || fflush(stdout) == EOF ? EXIT_FAILURE : EXIT_SUCCESS;
}
