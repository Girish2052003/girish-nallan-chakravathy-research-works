/* Print observed context values as Lean literals. Read limbs directly. */
#include "../../internal.h"
#include <stdio.h>
#include <stdlib.h>

static void integer(const ch_num *a)
{
    unsigned i;
    printf(" 0x");
    for (i = CH_LIMBS; i > 0; --i)
        printf("%0*lx", (int)(CH_W/4), (unsigned long)a->v[i-1]);
    printf("\n   ");
}

int main(void)
{
    static const unsigned profile[4] = {0,128,192,256};
    unsigned i, j;
    ch_ctx c;
    for (i=0; i<4; ++i) {
        if (!ch_init(&c,profile[i]) || c.n > CH_MAX_N) return EXIT_FAILURE;
        printf("theorem observed%u_%u : checked ",profile[i],CH_W);
        if (profile[i]) printf("factors%u",profile[i]);
        else printf("[3,5,7]");
        printf("\n    [");
        for (j=0; j<c.n; ++j) printf("%s%u",j?",":"",c.primes[j]);
        printf("]\n    %u %u %u %lu %lu %lu %lu %u %u\n   ",
               c.profile,c.n,c.salt_bits,(unsigned long)c.sizes.pk_bytes,
               (unsigned long)c.sizes.sk_bytes,(unsigned long)c.sizes.m_bytes,
               (unsigned long)c.sizes.ct_bytes,CH_W,c.words);
        integer(&c.p);
        integer(&c.order);
        integer(&c.half);
        integer(&c.one);
        integer(&c.two);
        integer(&c.rr);
        printf(" %lu = true := by decide +kernel\n",(unsigned long)c.factor);
        printf("#print axioms observed%u_%u\n",profile[i],CH_W);
    }
    return ferror(stdout) ? EXIT_FAILURE : EXIT_SUCCESS;
}
