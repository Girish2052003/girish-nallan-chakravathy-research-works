# SHAKE256 lane operations

Run `sh check.sh` with Lean 4.19.0. [Lanes.lean](Lanes.lean) treats a lane as two 32-bit words. Its results cover widening, shift and merge, half swapping, rotation by every permitted offset, XOR, the χ Boolean expression, the 25-lane π destination permutation and the rate-block address calculation. The C wrapper explicitly handles the zero shift to avoid shifting a C word by its full width. The model's `half_zero` states that the corresponding bit-vector expression is the identity.

The declarations describe word operations, without interpreting the full FIPS 202 standard, sponge state machine, constants, compiler or machine. See the [independent SHAKE256 and codec comparisons](../../../evidence/CODEC.txt) for end-to-end execution checks.
