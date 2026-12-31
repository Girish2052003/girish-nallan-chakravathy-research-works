/* Fixtures only. These values are public, including the private inputs. */
#include "tape.h"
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
#include "../tests/vectors.h"

#define CHECK(e) do { if (!(e)) { \
    fprintf(stderr, "profile %u, line %d failed (%s)\n", t, __LINE__, #e); \
    exit(EXIT_FAILURE); } } while (0)

static int empty(const void *src, size_t n)
{
    size_t i;
    const unsigned char *p;
    p = (const unsigned char *)src;
    for (i = 0; i < n; ++i) if (p[i]) return 0;
    return 1;
}

static void trial(const struct vector *v, int full)
{
    ch_keypair a;
    ch_packet b;
    ch_shared key;
    unsigned t;
    unsigned char *mem, *buf;
    size_t kg, enc;
    t = v->profile;
    kg = ch_tape_keygen_bytes(t);
    enc = ch_tape_encaps_bytes(t);
    CHECK(kg == 2UL * v->s && enc == 256UL * v->m && enc >= kg);
    CHECK(!ch_tape_keygen_bytes(17) && !ch_tape_encaps_bytes(17));
    mem = (unsigned char *)malloc(enc + 3);
    CHECK(mem != NULL);
    buf = mem + 1;
    memset(mem, 165, enc + 3);
    memset(&a, 165, sizeof a);
    CHECK(!ch_tape_keygen(t, &a, buf, kg-1));
    CHECK(empty(&a, sizeof a) && empty(buf, kg-1));
    CHECK(mem[0] == 165 && buf[kg-1] == 165);
    memset(buf, 165, kg);
    CHECK(!ch_tape_keygen(t, NULL, buf, kg) && empty(buf, kg));
    memset(&a, 165, sizeof a);
    CHECK(!ch_tape_keygen(t, &a, NULL, kg) && empty(&a, sizeof a));
    memset(buf, 165, enc+1);
    memset(&b, 165, sizeof b);
    CHECK(!ch_tape_encaps(t, &b, v->pk, v->p, buf, enc+1));
    CHECK(empty(&b, sizeof b) && empty(buf, enc+1));
    CHECK(mem[0] == 165 && buf[enc+1] == 165);
    memset(buf, 165, enc);
    memset(&b, 165, sizeof b);
    CHECK(!ch_tape_encaps(t, &b, v->pk, v->p-1, buf, enc));
    CHECK(empty(&b, sizeof b) && empty(buf, enc));
    memset(buf, 165, enc);
    CHECK(!ch_tape_encaps(17, &b, v->pk, v->p, buf, enc));
    CHECK(empty(&b, sizeof b) && empty(buf, enc));
    printf("Profile %u size, guard, failure and erase tests passed\n", t);
    if (full) {
        memset(mem, 165, enc+3);
        memset(buf, 136, kg);
        memcpy(buf + kg - v->s, v->sk, v->s);
        CHECK(ch_tape_keygen(t, &a, buf, kg) == 1);
        CHECK(mem[0] == 165 && buf[kg] == 165 && empty(buf, kg));
        CHECK(!memcmp(a.pk, v->pk, v->p) && !memcmp(a.sk, v->sk, v->s));
        CHECK(empty(a.pk+v->p, sizeof a.pk-v->p));
        CHECK(empty(a.sk+v->s, sizeof a.sk-v->s));
        memset(buf, 255, enc);
        memcpy(buf + enc - v->m, v->message, v->m);
        CHECK(ch_tape_encaps(t, &b, a.pk, v->p, buf, enc) == 1);
        CHECK(mem[0] == 165 && buf[enc] == 165 && empty(buf, enc));
        CHECK(!memcmp(b.ct, v->ct, v->c) && !memcmp(b.key, v->key, v->k));
        CHECK(empty(b.ct+v->c, sizeof b.ct-v->c));
        CHECK(ch_checked_decaps(t, &key, b.ct, v->c, a.sk, v->s) == 1);
        CHECK(!memcmp(key.key, v->key, v->k));
        if (!t) {
            memset(buf, 136, kg);
            CHECK(!ch_tape_keygen(t, &a, buf, kg));
            CHECK(empty(&a, sizeof a) && empty(buf, kg));
            memset(buf, 255, enc);
            CHECK(!ch_tape_encaps(t, &b, v->pk, v->p, buf, enc));
            CHECK(empty(&b, sizeof b) && empty(buf, enc));
        }
        printf("Profile %u last-draw keypair, ciphertext, keys, tails and erasure passed\n", t);
        ch_clear(&a, sizeof a);
        ch_clear(&b, sizeof b);
        ch_clear(&key, sizeof key);
    }
    free(mem);
    fflush(stdout);
}

int main(int argc, char **argv)
{
    unsigned i;
    int full, archive;
    full = argc == 2 && !strcmp(argv[1], "full");
    archive = argc == 2 && !strcmp(argv[1], "archive");
    if (!archive && !full && (argc != 2 || strcmp(argv[1], "light"))) return EXIT_FAILURE;
    for (i = archive ? 1U : 0U; i < sizeof examples / sizeof examples[0]; ++i)
        trial(examples+i, !i || full);
    return EXIT_SUCCESS;
}
