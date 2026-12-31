/* Memcheck test. Use only the public p=419 fixtures.
 * Secret bytes are undefined to the instrumentation during each call.
 * The API result, public key and transmitted ciphertext are made public
 * only when their producing function returns. */
#include "../../chord.h"
#include <valgrind/memcheck.h>
#include <stdio.h>
#include <string.h>

static int tape(void *state, unsigned char *dst, size_t n)
{
    if (n != 2) return 0;
    memcpy(dst, state, n);
    VALGRIND_MAKE_MEM_UNDEFINED(dst, n);
    return 1;
}

#define RELEASE(x) ((void)VALGRIND_MAKE_MEM_DEFINED(&(x), sizeof (x)))

int main(void)
{
    int rc;
    unsigned char a[2] = {9,136}, m[2] = {172,66};
    unsigned char pk[1], sk[2], ct[4], k[32], k2[32];
    if (!RUNNING_ON_VALGRIND) return 1;
    rc = ch_keygen(0,pk,1,sk,2,tape,a);
    RELEASE(rc);
    RELEASE(pk);
    if (rc != CH_OK || pk[0] != 158) return 2;
    rc = ch_encaps(0,ct,4,k,32,pk,1,tape,m);
    RELEASE(rc);
    RELEASE(ct);
    if (rc != CH_OK) return 3;
    VALGRIND_MAKE_MEM_UNDEFINED(sk, 2);
    rc = ch_decaps(0,k2,32,ct,4,sk,2);
    RELEASE(rc);
    RELEASE(k);
    RELEASE(k2);
    if (rc != CH_OK || memcmp(k,k2,32)) return 4;
    ct[3] ^= 1U;
    VALGRIND_MAKE_MEM_UNDEFINED(sk, 2);
    rc = ch_decaps(0,k2,32,ct,4,sk,2);
    RELEASE(rc);
    if (rc != CH_REJECT) return 5;
    puts("Tiny key generation, encapsulation, acceptance and rejection passed");
    return 0;
}
