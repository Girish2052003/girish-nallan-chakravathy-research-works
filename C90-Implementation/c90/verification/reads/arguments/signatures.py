"""Pointer contracts for C helper calls. Lower-case roles vary with the invocation."""
# C = context, N = number, P = pair (also point or curve).
# E = exponent allocation, F = validation marks, L = SHAKE lanes,
# K = shared key, Z = size record. '-' is not a pointer.
# b = pk, t = ct, s = sk, a = radix accumulator, i = recursive indices,
# r = input bytes, w = output bytes, x = provider-owned input or callback.
SIGNATURES={
    'append':'Ca-N','pop':'Ca-N','translate':'CNN-','apply_pad':'CPNE-',
    'encrypt':'CtKbNP','ch_keygen':'-b-s-xx','ch_encaps':'-t-K-b-xx','ch_decaps':'-K-t-s-',
    'ratio_term':'CNN-N','differential':'CPPPP','twice':'CPPP','multiple':'CPPNP',
    'collect':'CPPi-FN','ch_act':'CNNE','ch_valid':'CN','ch_param':'CNN-',
    'ch_clear':'w-','ch_set':'N-','ch_select':'NN-','ch_lt':'NN','ch_cmp':'NN',
    'ch_zero':'N','ch_bits':'N','ch_at':'N-','ch_read':'Nr-','ch_write':'w-N',
    'ch_scale':'N-','ch_div':'N-','ch_iadd':'NNN','ch_isub':'NNN',
    'ch_add':'CNNN','ch_sub':'CNNN','ch_half':'CNN','ch_mul':'CNNN','power':'CNNN',
    'ch_sqr':'CNN','ch_mont':'CNN','ch_norm':'CNN','ch_inv':'CNN','ch_leg':'CN',
    'ch_init':'C-','ch_get_sizes':'-Z','ch_bound':'CN','permute':'L','ch_shake':'w-r-',
}
def widths(mode):
    n=132 if mode==32 else 130
    return {'C':1376 if mode==32 else 1360,'N':n,'P':2*n,'E':131,'F':131,'L':400,'K':32,'Z':32}
