/* Contracts at validator call sites. Returned zero can leave the
 * destination uninitialized. Successful outputs are unconstrained. */
static int step_summary(const ch_ctx *c, point *out, const point *p,
                        const ch_num *k, const curve *f)
{
    /*@ assert \valid(out) && \initialized(p) && \initialized(k) && \initialized(f); */
    if (COIN) return 0;
    ANY(*out);
    return COIN;
}
static int tree_summary(const ch_ctx *c, const curve *f, const point *p,
                        const unsigned *indices, unsigned n,
                        unsigned char *seen, ch_num *bound, unsigned parent)
{
    /*@ assert 1 <= n <= COUNT && n < parent; */
    /*@ assert \initialized(f) && \initialized(p) && \initialized(bound); */
    /*@ assert \valid_read(indices + (0 .. n-1)); */
    /*@ assert \initialized(seen + (0 .. COUNT-1)); */
    Frama_C_make_unknown((char *)seen, COUNT);
    ANY(*bound);
    return Frama_C_interval(-1,1);
}
#define multiple step_summary

