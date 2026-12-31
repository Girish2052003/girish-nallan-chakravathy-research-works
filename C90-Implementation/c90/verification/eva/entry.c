/* Abstract interpretation of selected C entry points on parameter-sized
 * caller objects. This test harness is excluded from all library builds. */
#include <__fc_builtin.h>
#include "../../single/chord_bounded.c"
#if PROFILE == 128
#define N 75
#define PK 65
#define SK 38
#define CT 250
#define M 130
#define G 93
#define W ((520+CH_W-1)/CH_W)
#elif PROFILE == 192
#define N 104
#define PK 97
#define SK 52
#define CT 374
#define M 194
#define G 136
#define W ((777+CH_W-1)/CH_W)
#elif PROFILE == 256
#define N 131
#define PK 129
#define SK 66
#define CT 498
#define M 258
#define G 178
#define W ((1030+CH_W-1)/CH_W)
#else
#error "missing profile"
#endif

#define S (4*PROFILE+1-N)
#define ANY(x) Frama_C_make_unknown((char *)&(x),sizeof (x))

static ch_ctx ctx;
static ch_num a, b, d;
static unsigned char pk[PK], sk[SK], ct[CT], msg[M], raw[G], key[32], other[CT];
static signed char ex[N];

static void setup(void)
{
    ANY(ctx);
    ctx.n = N;
    ctx.words = W;
    ctx.profile = PROFILE;
    ctx.salt_bits = S;
    ctx.sizes.pk_bytes = PK;
    ctx.sizes.sk_bytes = SK;
    ctx.sizes.ct_bytes = CT;
    ctx.sizes.m_bytes = M;
    {
        unsigned i;
        for (i = W; i < CH_LIMBS; ++i) ctx.p.v[i] = 0;
        ctx.p.v[W-1] = PROFILE == 128 ? 179 : PROFILE == 192 ? 359 : 39;
    }
    ANY(a);
    ANY(b);
    ANY(d);
}
void integers(void)
{
    unsigned ell;
    setup();
    ell = Frama_C_unsigned_int_interval(3,911);
    ch_scale(&a,ell);
    (void)ch_div(&b,ell);
    ch_select(&a,&b,Frama_C_unsigned_int_interval(0,1));
    (void)ch_cmp(&a,&b);
    (void)ch_zero(&a);
    (void)ch_at(&a,Frama_C_unsigned_int_interval(0,1400));
    (void)ch_bits(&b);
    ch_iadd(&d,&a,&b);
    ch_isub(&a,&d,&b);
}
void field(void)
{
    setup();
    ch_add(&ctx,&d,&a,&b);
    ch_half(&ctx,&a,&a);
    ch_sub(&ctx,&b,&a,&b);
    translate(&ctx,&d,&b,0);
    translate(&ctx,&d,&b,1);
}
void product(void)
{
    setup();
    ch_mul(&ctx,&a,&a,&b);
    ch_mul(&ctx,&d,&a,&b);
}
void order(void)
{
    setup();
    (void)ch_bound(&ctx,&a);
}
void wire(void)
{
    setup();
    ANY(pk);
    ch_read(&d,pk,PK);
    ch_write(pk,PK,&d);
    ANY(raw);
    ANY(sk);
    exponents(&ctx,ex,raw,G,S);
    exponents(&ctx,ex,sk,SK,0);
}
void byte_ops(void)
{
    unsigned choice;
    setup();
    ANY(ct);
    ANY(other);
    choice = below(ct,other,CT);
    pick(ct,other,CT,choice);
    keep(ct,CT,choice);
    output(ct,CT,CT);
}
void encode(void)
{
    setup();
    ANY(ct);
    append(&ctx,ct,CT,&a);
    ANY(msg);
    append(&ctx,msg,M,&b);
}
void squeeze(void)
{
    ANY(msg);
    ch_shake(raw,G,msg,M);
    ch_shake(key,32,msg,M);
}
void transcript(void)
{
    setup();
    ANY(pk);
    ANY(msg);
    hash(&ctx,raw,G,71,pk,msg);
    hash(&ctx,key,32,72,pk,msg);
}
void parameter(void)
{
    setup();
    ch_param(&ctx,&d,&a,Frama_C_unsigned_int_interval(0,255));
}
void read_digit(void)
{
    setup();
    ANY(ct);
    pop(&ctx,ct,CT,&b);
    ANY(msg);
    pop(&ctx,msg,M,&d);
}
void group(void)
{
    point p, q;
    curve f;
    setup();
    ANY(p);
    ANY(q);
    ANY(f);
    start_curve(&ctx,&f,&a);
    twice(&ctx,&p,&p,&f);
    differential(&ctx,&q,&p,&q,&p);
}
