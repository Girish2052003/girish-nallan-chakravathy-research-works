/* Profile 256 on an emulated 32-bit target. Test each operation against
 * the same public byte fixtures in a separate process. */
#define main chord_combined_test
#include "test.c"
#undef main

int main(int argc, char **argv)
{
    const struct vector *v;
    unsigned t;
    ch_keypair a;
    ch_packet b;
    ch_shared key;
    unsigned char *buf, *mem;
    size_t n;
    if (argc != 2) return EXIT_FAILURE;
    v = &examples[3];
    t = v->profile;
    CHECK(t == 256);
    if (!strcmp(argv[1], "decaps")) {
        CHECK(ch_checked_decaps(t, &key, v->ct, v->c, v->sk, v->s) == 1);
        CHECK(!memcmp(key.key, v->key, v->k));
        puts("Profile 256 decapsulation matched");
        return EXIT_SUCCESS;
    }
    if (!strcmp(argv[1], "keygen")) {
        trial(v, 0);
        n = ch_tape_keygen_bytes(t);
        CHECK(n == 2UL * v->s);
        mem = (unsigned char *)malloc(n+2);
        CHECK(mem != NULL);
        memset(mem, 165, n+2);
        buf = mem+1;
        memset(buf, 136, n);
        memcpy(buf+n-v->s, v->sk, v->s);
        CHECK(ch_tape_keygen(t, &a, buf, n) == 1);
        CHECK(!memcmp(a.pk, v->pk, v->p) && !memcmp(a.sk, v->sk, v->s));
        CHECK(empty(a.pk+v->p, sizeof a.pk-v->p));
        CHECK(empty(a.sk+v->s, sizeof a.sk-v->s));
    } else if (!strcmp(argv[1], "encaps")) {
        n = ch_tape_encaps_bytes(t);
        CHECK(n == 256UL * v->m);
        mem = (unsigned char *)malloc(n+2);
        CHECK(mem != NULL);
        memset(mem, 165, n+2);
        buf = mem+1;
        memset(buf, 255, n);
        memcpy(buf+n-v->m, v->message, v->m);
        CHECK(ch_tape_encaps(t, &b, v->pk, v->p, buf, n) == 1);
        CHECK(!memcmp(b.ct, v->ct, v->c) && !memcmp(b.key, v->key, v->k));
        CHECK(empty(b.ct+v->c, sizeof b.ct-v->c));
    } else return EXIT_FAILURE;
    CHECK(mem[0] == 165 && mem[n+1] == 165 && empty(buf, n));
    free(mem);
    printf("Profile 256 %s matched including tails and erasure\n", argv[1]);
    return EXIT_SUCCESS;
}
