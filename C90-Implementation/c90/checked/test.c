/* Public reference fixtures only. The successful cases use the *last*
 * eligible slot, so the first 255 message candidates are all rejected. */
#include "checked.h"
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
#define SEED(x) memset(&(x), 165, sizeof (x))
#define EMPTY(x) zeros(&(x), sizeof (x))

static int zeros(const void *src, size_t n)
{
    size_t i;
    const unsigned char *p;
    p = (const unsigned char *)src;
    for (i = 0; i < n; ++i) if (p[i]) return 0;
    return 1;
}

struct tape {
    const struct vector *v;
    unsigned count, last, fail;
};
static int read_tape(void *state, unsigned char *out, size_t n)
{
    struct tape *s;
    const unsigned char *good;
    s = (struct tape *)state;
    if (s->count >= s->last) abort();
    if (s->last == 2) {
        if (n != s->v->s) abort();
        good = s->v->sk;
    } else {
        if (n != s->v->m) abort();
        good = s->v->message;
    }
    ++s->count;
    if (s->count == s->fail) {
        memcpy(out, good, n/2);
        return 0;
    }
    if (s->count == s->last || s->fail)
        memcpy(out, good, n);
    else
        memset(out, s->last == 2 ? 136 : 255, n);
    return 1;
}

static void test(const struct vector *v, int full)
{
    unsigned t, i;
    struct tape s;
    ch_keypair a;
    ch_packet b;
    ch_shared k;
    t = v->profile;
    s.v = v;
    s.count = 0;
    s.last = 2;
    s.fail = 1;
    SEED(a);
    CHECK(!ch_checked_keygen(t, 0, read_tape, &s));
    CHECK(!ch_checked_keygen(t, &a, 0, &s) && EMPTY(a));
    SEED(a);
    CHECK(!ch_checked_keygen(17, &a, read_tape, &s) && EMPTY(a));
    SEED(b);
    CHECK(!ch_checked_encaps(t, &b, v->pk, v->p-1, read_tape, &s) && EMPTY(b));
    SEED(b);
    CHECK(!ch_checked_encaps(t, &b, 0, v->p, read_tape, &s) && EMPTY(b));
    SEED(k);
    CHECK(!ch_checked_decaps(t, &k, v->ct, (size_t)-1, v->sk, v->s) && EMPTY(k));
    SEED(k);
    CHECK(!ch_checked_decaps(t, &k, v->ct, v->c, v->sk, v->s+1) && EMPTY(k));
    CHECK(!s.count);
    SEED(a);
    CHECK(!ch_checked_keygen(t, &a, read_tape, &s) && EMPTY(a) && s.count == 1);
    if (!t) {
        s.fail = 2;
        s.count = 0;
        SEED(a);
        CHECK(!ch_checked_keygen(t, &a, read_tape, &s) && EMPTY(a) && s.count == 2);
        s.last = 256;
        for (i = 1; i <= 256; ++i) {
            SEED(b);
            s.count = 0;
            s.fail = i;
            CHECK(!ch_checked_encaps(t, &b, v->pk, v->p, read_tape, &s));
            CHECK(EMPTY(b) && s.count == i);
        }
        puts("Tiny partial-fill failure at both recipient draws and every message draw passed");
    }
    printf("Profile %u guards and clearing passed\n",t);
    fflush(stdout);
    if (!full) return;
    s.count = s.fail = 0;
    s.last = 2;
    SEED(a);
    CHECK(ch_checked_keygen(t, &a, read_tape, &s) == 1 && s.count == 2);
    CHECK(!memcmp(a.pk, v->pk, v->p) && !memcmp(a.sk, v->sk, v->s));
    CHECK(zeros(a.pk+v->p, sizeof a.pk-v->p) && zeros(a.sk+v->s, sizeof a.sk-v->s));
    s.count = 0;
    s.last = 256;
    SEED(b);
    CHECK(ch_checked_encaps(t, &b, a.pk, v->p, read_tape, &s) == 1 && s.count == 256);
    CHECK(!memcmp(b.ct, v->ct, v->c) && !memcmp(b.key, v->key, v->k));
    CHECK(zeros(b.ct+v->c, sizeof b.ct-v->c));
    SEED(k);
    CHECK(ch_checked_decaps(t, &k, b.ct, v->c, a.sk, v->s) == 1);
    CHECK(!memcmp(b.key, k.key, v->k));
    if (!t) {
        b.ct[v->c-1] ^= 1U;
        CHECK(!ch_checked_decaps(t, &k, b.ct, v->c, a.sk, v->s) && EMPTY(k));
    }
    printf("Profile %u last-candidate exchange and zero tails passed\n", t);
    fflush(stdout);
}
int main(int argc, char **argv)
{
    unsigned i;
    int full;
    full = argc == 2 && !strcmp(argv[1],"full");
    if (!full && (argc != 2 || strcmp(argv[1],"light"))) return EXIT_FAILURE;
    for (i = 0; i < sizeof examples / sizeof examples[0]; ++i)
        test(examples+i, !i || full);
    return EXIT_SUCCESS;
}
