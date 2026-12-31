/* Known-answer exchanges and local error handling. Public test data only. */
#include "../chord.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct vector {
    unsigned profile;
    const unsigned char *pk; size_t p;
    const unsigned char *sk; size_t s;
    const unsigned char *message; size_t m;
    const unsigned char *ct; size_t c;
    const unsigned char *key; size_t k;
};
#include "vectors.h"

#define CHECK(e) do { if (!(e)) { \
    fprintf(stderr, "profile %u, line %d failed (%s)\n", t, __LINE__, #e); \
    exit(EXIT_FAILURE); } } while (0)

struct stream {
    const unsigned char *data;
    size_t n;
    unsigned count, fail;
};
static int draw(void *arg, unsigned char *out, size_t n)
{
    struct stream *s;
    s = (struct stream *)arg;
    if (s->n != n) return 0;
    ++s->count;
    if (s->count == s->fail) {
        memcpy(out, s->data, n/2);
        return 0;
    }
    memcpy(out, s->data, n);
    return 1;
}

static int zero(const unsigned char *a, size_t n)
{
    size_t i;
    for (i = 0; i < n; ++i) if (a[i] != 0) return 0;
    return 1;
}

static void test(const struct vector *v, int full)
{
    unsigned t;
    unsigned char pk[CH_PK_MAX], sk[CH_SK_MAX], ct[CH_CT_MAX];
    unsigned char send[CH_KEY_BYTES], recv[CH_KEY_BYTES];
    struct stream s;
    ch_sizes z;
    t = v->profile;
    CHECK(ch_get_sizes(t,&z) == CH_OK);
    CHECK(z.pk_bytes == v->p && z.sk_bytes == v->s && z.ct_bytes == v->c);
    CHECK(z.m_bytes == v->m && v->k == CH_KEY_BYTES);
    s.data = v->sk;
    s.n = v->s;
    s.count = 0;
    s.fail = 1;
    CHECK(ch_keygen(t,pk,v->p,sk,v->s,draw,&s) == CH_RANDOM);
    CHECK(zero(pk,v->p) && zero(sk,v->s));
    CHECK(ch_encaps(t,ct,v->c,recv,v->k,pk,v->p,draw,&s) == CH_INVALID);
    CHECK(zero(ct,v->c) && zero(recv,v->k));
    memset(recv, 42, v->k);
    CHECK(ch_decaps(t,recv,v->k,v->ct,v->c-1,v->sk,v->s) == CH_REJECT);
    CHECK(zero(recv,v->k));
    memset(ct,255,v->c);
    CHECK(ch_decaps(t,recv,v->k,ct,v->c,v->sk,v->s) == CH_REJECT);
    CHECK(zero(recv,v->k));
    printf("Profile %u lengths, invalid encodings, entropy failure and clearing passed\n",t);
    fflush(stdout);
    if (!full) return;
    s.fail = 0;
    s.count = 0;
    CHECK(ch_keygen(t,pk,v->p,sk,v->s,draw,&s) == CH_OK && s.count == 2);
    CHECK(!memcmp(pk,v->pk,v->p) && !memcmp(sk,v->sk,v->s));
    s.data = v->message;
    s.n = v->m;
    s.count = 0;
    CHECK(ch_encaps(t,ct,v->c,send,v->k,pk,v->p,draw,&s) == CH_OK);
    CHECK(s.count == 256 && !memcmp(ct,v->ct,v->c) && !memcmp(send,v->key,v->k));
    CHECK(ch_decaps(t,recv,v->k,ct,v->c,sk,v->s) == CH_OK);
    CHECK(!memcmp(send,recv,v->k));
    printf("Profile %u key generation, ciphertext, sender and recipient key matched\n",t);
    fflush(stdout);
    if (t == 0) {
        ct[v->c-1] ^= 1U;
        CHECK(ch_decaps(t,recv,v->k,ct,v->c,sk,v->s) == CH_REJECT);
        CHECK(zero(recv,v->k));
        memset(ct,255,v->m);
        s.data = ct;
        s.count = 0;
        CHECK(ch_encaps(t,ct+v->m,v->c,send,v->k,pk,v->p,draw,&s) == CH_RETRY);
        CHECK(zero(send,v->k) && zero(ct+v->m,v->c));
        sk[0] |= 240U;
        CHECK(ch_decaps(t,recv,v->k,v->ct,v->c,sk,v->s) == CH_INVALID);
        CHECK(zero(recv,v->k));
        puts("Tiny re-encryption rejection, pool exhaustion and invalid secret passed");
    }
}
int main(int argc, char **argv)
{
    unsigned i;
    if (argc != 2) return EXIT_FAILURE;
    if (strcmp(argv[1],"light") && strcmp(argv[1],"full") &&
        strcmp(argv[1],"0") && strcmp(argv[1],"128") &&
        strcmp(argv[1],"192") && strcmp(argv[1],"256")) return EXIT_FAILURE;
    for (i=0; i < sizeof examples / sizeof examples[0]; ++i) {
        if (!strcmp(argv[1],"light")) test(examples+i,i==0);
        else if (!strcmp(argv[1],"full")) test(examples+i,1);
        else if ((unsigned)atoi(argv[1]) == examples[i].profile) {
            test(examples+i,1);
            return EXIT_SUCCESS;
        }
    }
    return strcmp(argv[1],"light") && strcmp(argv[1],"full") ? EXIT_FAILURE : EXIT_SUCCESS;
}
