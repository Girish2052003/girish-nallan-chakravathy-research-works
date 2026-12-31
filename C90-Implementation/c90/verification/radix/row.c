/* CBMC entry for a complete row with the public dimensions fixed.
 * The loop uses only bytes, unsigned int and size_t, with no limb accesses.
 * The nine symbolic bits cover every legal i, including i = n-1. */
#include <assert.h>
#include <stddef.h>

extern unsigned nondet_unsigned(void);

void row_case(void)
{
    size_t i = nondet_unsigned() & 511U, j;
    size_t n = BYTES, m = DIGIT;
    unsigned char acc[BYTES], out[BYTES], b[DIGIT];
    unsigned carry, t;
    __CPROVER_assume(i < n);
    __CPROVER_havoc_object(acc);
    __CPROVER_havoc_object(b);
    __CPROVER_havoc_object(out);
#include "row.inc"
    assert(i+j == n);
}
