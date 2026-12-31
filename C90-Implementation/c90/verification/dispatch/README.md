# Public API decisions in the C source

Run `sh check.sh` with CBMC 6.11.0, GCC, Python 3 and the multilib headers described in [the CBMC guide](../bmc/README.md). [The recorded run](CHECKS.txt) covers three APIs, profiles 128, 192 and 256, and the LP64 and ILP32 models. All 18 analyses passed. The 5,118 properties include generated safety and unwinding checks, with many repeated across cases.

[extract.py](extract.py) copies seven complete definitions verbatim from [chord.c](../../chord.c). The runner pins the generated include file, its inputs, the harness and replay script. It checks strict C90 syntax separately and runs CBMC with unwinding assertions, bounds, pointers, pointer overflow, signed overflow, division and shift checks. Production profile sizes come from the original `ch_get_sizes`. A global bound of 502 exceeds the largest of the copied loops.

[The drivers](interface.c) compare each response against an independent decision tree. An arbitrary unsigned byte position establishes the result for every position within its stated range. The fixed arrays for each test are valid, disjoint where required, and initialized. The unused contents are unconstrained.

| Case | Checked decisions and data |
| --- | --- |
| `generate` | Two possible provider responses with arbitrary integer statuses, exact counts of draws and evaluations, zero public value, exhaustion, earlier arithmetic failure, second dummy failure, first acceptable byte string, high nibble clearing, both outputs on failure |
| `send` | Public key zero, upper bound and validator checks, provider failure, no valid draw, encryption status, all ciphertext and shared key bytes including clearing |
| `receive` | Arbitrary ciphertext length, parsing failure, secret format, computed zero key, action failure, mask failure, encryption failure, comparison with an independent `memcmp`, acceptance, every returned key byte |

## Contracts

The distinction between two kinds of failure matters. In key generation a second provider failure discards any earlier choice. A second arithmetic failure after a usable first choice cannot replace it. In encapsulation an exhausted message pool takes precedence over a dummy encryption failure.

The C implementation of byte selection, masking, number input/output, comparisons and ciphertext matching runs in these checks. The model supplies the profile sizes and count, arbitrary half-bound limbs, arbitrary action and encryption data, Boolean success and validation results and a three-valued message sampling status. The public action result is represented by its byte-width encoding. The model treats hashing, group computation, message sampling, parsing and padding as separate calls with the indicated output frames. A wipe is modeled as writing zero bytes. The arbitrary input and return values intentionally include combinations that a real helper may never produce.

These checks assume the caller objects and supported profile parameters above. They prove decision and byte-selection properties under the call contracts. They leave the semantics and validity of the supplied helper outcomes to their respective checks. The [Lean control model](../control/README.md) states the related functional rules. The correspondence between that model and this independently written C harness is reviewed by inspection.
