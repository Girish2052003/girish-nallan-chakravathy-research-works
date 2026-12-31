/* C90 test program for Valgrind. The inputs come from public fixtures. */
#include "../../checked/checked.h"
#include <valgrind/memcheck.h>
#include <stdio.h>
#include <string.h>

struct vector {
    unsigned profile;
    const unsigned char *pk; size_t p;
    const unsigned char *sk; size_t s;
    const unsigned char *message; size_t m;
    const unsigned char *ct; size_t c;
    const unsigned char *key; size_t k;
};
#include "../../tests/vectors.h"

struct source {
    const unsigned char *tape;
    size_t n;
    unsigned count;
};

static int draw(void *state, unsigned char *dst, size_t n)
{
    struct source *s;
    s = state;
    if (s->n != n) return 0;
    ++s->count;
    memcpy(dst,s->tape,n);
    VALGRIND_MAKE_MEM_UNDEFINED(dst,n);
    return 1;
}

#define REVEAL(obj) ((void)VALGRIND_MAKE_MEM_DEFINED(&(obj), sizeof (obj)))

static int exercise(const struct vector *v)
{
    struct source s;
    ch_keypair keys;
    ch_packet packet;
    ch_shared received;
    int success;
    s.tape = v->sk;
    s.n = v->s;
    s.count = 0;
    success = ch_checked_keygen(v->profile,&keys,draw,&s);
    REVEAL(success);
    REVEAL(keys.pk);
    if (!success || s.count != 2 || memcmp(keys.pk,v->pk,v->p)) return 2;
    printf("Profile %u checked key generation passed\n",v->profile);
    fflush(stdout);

    s.tape = v->message;
    s.n = v->m;
    s.count = 0;
    success = ch_checked_encaps(v->profile,&packet,keys.pk,v->p,draw,&s);
    REVEAL(success);
    REVEAL(packet.ct);
    if (!success || s.count != 256 || memcmp(packet.ct,v->ct,v->c)) return 3;
    printf("Profile %u checked encapsulation passed\n",v->profile);
    fflush(stdout);

    VALGRIND_MAKE_MEM_UNDEFINED(keys.sk,v->s);
    success = ch_checked_decaps(v->profile,&received,packet.ct,v->c,keys.sk,v->s);
    REVEAL(success);
    REVEAL(keys.sk);
    REVEAL(packet.key);
    REVEAL(received.key);
    if (!success || memcmp(keys.sk,v->sk,v->s) ||
        memcmp(packet.key,v->key,v->k) || memcmp(received.key,v->key,v->k))
        return 4;
    ch_clear(&keys,sizeof keys);
    ch_clear(&packet,sizeof packet);
    ch_clear(&received,sizeof received);
    printf("Profile %u checked decapsulation and key agreement passed\n",v->profile);
    return 0;
}

int main(int argc, char **argv)
{
    unsigned n;
    if (!RUNNING_ON_VALGRIND || argc != 2) return 1;
    if (!strcmp(argv[1],"0")) n = 0;
    else if (!strcmp(argv[1],"128")) n = 1;
    else if (!strcmp(argv[1],"192")) n = 2;
    else if (!strcmp(argv[1],"256")) n = 3;
    else return 1;
    return exercise(examples+n);
}
