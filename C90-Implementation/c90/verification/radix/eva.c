/* Full C helpers, using Frama-C Eva to check the i386 machine model.
 * Arbitrary initialized words, public buffer sizes and separate arrays. */
#include <__fc_builtin.h>
#include "field.c"
#include "append.inc"
#include "pop.inc"

#if CH_W != 16 || CH_LIMBS != 65 || ULONG_MAX != 4294967295UL
#error This driver requires the 32-bit unsigned long model.
#endif

static ch_ctx ctx;
static ch_num value;
static unsigned char message[MSG], packet[CT];

void from_words(void)
{
    Frama_C_make_unknown((char *)&ctx.half, sizeof ctx.half);
    ctx.sizes.pk_bytes = DIGIT;
    Frama_C_make_unknown((char *)&value, sizeof value);
    Frama_C_make_unknown((char *)message, sizeof message);
    append(&ctx, message, MSG, &value);
    Frama_C_make_unknown((char *)packet, sizeof packet);
    append(&ctx, packet, CT, &value);
}

void to_words(void)
{
    Frama_C_make_unknown((char *)&ctx.half, sizeof ctx.half);
    Frama_C_make_unknown((char *)message, sizeof message);
    pop(&ctx, message, MSG, &value);
    Frama_C_make_unknown((char *)packet, sizeof packet);
    pop(&ctx, packet, CT, &value);
}
