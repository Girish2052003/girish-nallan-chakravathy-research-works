/* C90 research example. Supply a trusted, external entropy source.
 * Opening a file does not establish that its contents are random. */
#include "chord.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int read_entropy(void *state, unsigned char *dst, size_t n)
{
    FILE *source;
    source = (FILE *)state;
    return fread(dst, 1, n, source) == n && !ferror(source);
}

int main(int argc, char **argv)
{
    ch_sizes z;
    unsigned profile;
    unsigned char pk[CH_PK_MAX], sk[CH_SK_MAX], ct[CH_CT_MAX];
    unsigned char sender[CH_KEY_BYTES], receiver[CH_KEY_BYTES];
    unsigned difference;
    int status;
    size_t i;
    FILE *source;
    if (argc != 3 || (strcmp(argv[1],"128") && strcmp(argv[1],"192") &&
                      strcmp(argv[1],"256"))) {
        fputs("Usage: chord_demo (128|192|256) entropy-file\n", stderr);
        return EXIT_FAILURE;
    }
    profile = (unsigned)atoi(argv[1]);
    if (ch_get_sizes(profile,&z) != CH_OK) return EXIT_FAILURE;
    source = fopen(argv[2],"rb");
    if (!source) {
        perror("Opening entropy source");
        return EXIT_FAILURE;
    }
    status = ch_keygen(profile,pk,z.pk_bytes,sk,z.sk_bytes,read_entropy,source);
    if (status == CH_OK)
        status = ch_encaps(profile,ct,z.ct_bytes,sender,sizeof sender,
                           pk,z.pk_bytes,read_entropy,source);
    fclose(source);
    if (status == CH_OK)
        status = ch_decaps(profile,receiver,sizeof receiver,ct,z.ct_bytes,sk,z.sk_bytes);
    difference = 0;
    if (status == CH_OK) {
        for (i = 0; i < CH_KEY_BYTES; ++i)
            difference |= (unsigned)(sender[i] ^ receiver[i]);
    }
    ch_clear(sk,sizeof sk);
    ch_clear(sender,sizeof sender);
    ch_clear(receiver,sizeof receiver);
    if (status != CH_OK || difference != 0) {
        fprintf(stderr,"Experiment failed (KEM status %d, mismatch %u)\n",
                status, (unsigned)(difference != 0));
        return EXIT_FAILURE;
    }
    printf("Profile %u agreement passed. Bytes: pk %lu, sk %lu, ct %lu, key %u\n",
           profile,(unsigned long)z.pk_bytes,(unsigned long)z.sk_bytes,
           (unsigned long)z.ct_bytes,(unsigned)CH_KEY_BYTES);
    return EXIT_SUCCESS;
}
