/* One symbolic step of the validator's compacted index list.
 * Induction uses exactly the loop body copied by prefix.sh. */
#include <assert.h>
#include "../../internal.h"

struct indices_array { unsigned ix[CH_MAX_N]; };
struct seen_array { unsigned char seen[CH_MAX_N]; };
extern struct indices_array nondet_ix(void);
extern struct seen_array nondet_seen(void);
extern unsigned nondet_unsigned(void);

int main(void)
{
    struct indices_array storage;
    struct seen_array flags;
    unsigned *indices;
    unsigned char *seen;
    unsigned i, count, before, j, prior;
    storage = nondet_ix();
    flags = nondet_seen();
    indices = storage.ix;
    seen = flags.seen;
    i = nondet_unsigned();
    count = nondet_unsigned();
    j = nondet_unsigned();
    __CPROVER_assume(i < CH_MAX_N && count <= i && j < CH_MAX_N);
    before = count;
    prior = indices[j];
#include "step.inc"
    assert(count <= i+1);
    assert(count == before + (unsigned)(seen[i] == 0));
    if (j < before) assert(indices[j] == prior);
    if (before <= j && j < count) assert(indices[j] == i);
    if (j >= count) assert(indices[j] == prior);
    return 0;
}
