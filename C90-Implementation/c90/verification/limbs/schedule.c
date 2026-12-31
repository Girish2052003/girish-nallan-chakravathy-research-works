/* C90 exporter of public exponent schedules. The included functions are
 * copied byte-for-byte from field.c. Only the two arithmetic calls are
 * traced. This exporter never consumes private keys or ciphertexts. */
#include <stdio.h>
#include <stdlib.h>
#include "field.c"

#define REQUIRE(test) do { if (!(test)) { \
    fprintf(stderr, "Schedule export failed at line %d\n", __LINE__); \
    exit(EXIT_FAILURE); } } while (0)

static char bits[CH_LIMBS * CH_W + 1];
static unsigned count;
static const ch_ctx *owner;
static const ch_num *base;

static void observe_square(const ch_ctx *c, ch_num *r, const ch_num *a)
{
    REQUIRE(c == owner && r == a && r != base);
    REQUIRE(count < CH_LIMBS * CH_W);
    REQUIRE(ch_cmp(a, &c->one) == 0);
    bits[count++] = '0';
}

static void observe_mul(const ch_ctx *c, ch_num *r, const ch_num *a, const ch_num *b)
{
    REQUIRE(c == owner && r != base && r == a && b == base);
    REQUIRE(count > 0 && bits[count-1] == '0');
    bits[count-1] = '1';
}

#define ch_sqr observe_square
#define ch_mul observe_mul
#define power capture_power
#define ch_inv capture_inv
#define ch_leg capture_leg
#include "power.inc"
#undef ch_sqr
#undef ch_mul
#undef power
#undef ch_inv
#undef ch_leg

static void print_num(const ch_num *x)
{
    unsigned i;
    printf(" 0x");
    for (i = CH_LIMBS; i > 0; --i)
        printf("%0*lx", (int)(CH_W/4), (unsigned long)x->v[i-1]);
    putchar('\n');
}

static void emit(const ch_ctx *c, unsigned leg)
{
    ch_num t;
    unsigned n;
    const char *name;
    n = c->profile;
    name = leg ? "symbol" : "inverse";
    count = 0;
    owner = c;
    base = &c->one;
    if (leg) {
        (void)capture_leg(c, base);
    } else {
        REQUIRE(capture_inv(c, &t, base) == 1);
    }
    REQUIRE(count > 0 && bits[0] == '1');
    bits[count] = '\0';
    printf("def %s%u_%u : String := \"%s\"\n", name, n, (unsigned)CH_W, bits);
    printf("theorem %sBits%u_%u : value 0 (readBits %s%u_%u) = ",
           name, n, (unsigned)CH_W, name, n, (unsigned)CH_W);
    if (leg) putchar('(');
    if (n) printf("modulus factors%u", n);
    else printf("419");
    printf("%s := by decide +kernel\n", leg ? " - 1)/2" : " - 2");
    printf("#print axioms %sBits%u_%u\n", name, n, (unsigned)CH_W);
}

int main(void)
{
    static const unsigned profile[] = {0, 128, 192, 256};
    unsigned i, p, w;
    ch_ctx c;
    w = CH_W;
    for (i = 0; i < 4; ++i) {
        p = profile[i];
        REQUIRE(ch_init(&c, p));
        emit(&c, 0);
        emit(&c, 1);
        printf("theorem profile%u_%u : Profile (2^%u) %u %u %lu\n",
               p, w, w, c.words, (unsigned)CH_LIMBS, (unsigned long)c.factor);
        print_num(&c.p);
        print_num(&c.one);
        print_num(&c.rr);
        printf(" inverse%u_%u symbol%u_%u := by\n", p,w,p,w);
        printf("  apply profile_laws\n");
        if (p) printf("  · exact Chord.OrderCheck.p%u\n", p);
        else puts("  · exact tiny_prime");
        puts("  · decide +kernel");
        printf("  · exact inverseBits%u_%u\n", p, w);
        printf("  · exact symbolBits%u_%u\n", p, w);
        printf("#print axioms profile%u_%u\n\n", p,w);
    }
    return ferror(stdout) ? EXIT_FAILURE : EXIT_SUCCESS;
}
