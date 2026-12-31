# Message handling, encryption and parsing

The CBMC programs check byte-level control of the helpers between the [API dispatch](../dispatch/README.md) and the arithmetic and hash layers. Use `sh check.sh` with CBMC 6.11.0, GCC, Python 3 and the [multilib setup](../bmc/README.md). [CBMC.txt](CBMC.txt) records four cases per production profile on LP64 and ILP32, with unwinding assertions, array bounds, pointer and overflow checks, signed overflow, division and shift checks. Run `sh check-lean.sh` with Lean 4.19.0 to regenerate [CHECKS.txt](CHECKS.txt).

[extract.py](extract.py) copies the original definitions of `pick`, `below`, `message`, `exponents`, `hash`, `encrypt` and `unpack`. It also copies `draw_message` with the loop boundary transformation described below. The runner reports the input and generated source digests. The replay compiles [the harness](frame.c) with strict C90 diagnostics and runs a separate solver instance per case.

| Entry | What is checked |
| --- | --- |
| `write_case` | Message digit order, complete G and H input frames including separator and profile bytes, output lengths, every signed exponent and salt bit, sender route, ciphertext digit order, both status bits and the full output buffers |
| `parse_case` | Three successive quotient calls in reverse order, retention of the two body digits and coefficient, rejection of every out-of-range salt, conditional call to field conversion and validation, and exact return rule |
| `select_case` | Big-endian borrow comparison against an independent forward lexicographic scan and selection at every byte for arbitrary candidate, bound, mask, previous buffer and Boolean flag |
| `sample_case` | Initial bound and mask, arbitrary one of 256 provider calls, provider failure, preservation of a previous choice and first eligible selection. The final split consumes precisely the selected bytes and returns the two required values |

## Induction boundary

The extractor replaces the single loop header with a call to `at_head`, the selected index assignment and a guard. It verifies that reversing this substitution restores the original bytes. The iterator body, early return, final decode and status are copied without change. The harness first checks the real initialization, including every zero byte and a mask computed independently from the top byte of the bound. It then supplies an arbitrary legal loop state. At index zero the flag is false. At later positions an existing choice may hold any bytes. If the flag is false all chosen bytes remain zero. The index ranges from 0 through 255. A successful provider supplies an arbitrary full buffer. On failure the body must return `CH_RANDOM` without decoding.

The observation at the final split is taken immediately after the selected step. It serves as a probe of the updated state at intermediate positions. Only at position 255 does the unsplit program perform that final decode. [SamplerLoop.lean](SamplerLoop.lean) models the step relation, proves that it preserves the admissible states, and composes it with the [existing control proofs](../control/README.md). The resulting calculation covers every tape of 256 responses, stops on the first failure, and still consumes all 256 successful calls if a usable candidate appears early.

The combined argument depends on matching the source-level postconditions to the Lean step relation, the actual loop header and the call contracts. That matching is a manual review boundary. A direct unrolled solver experiment with a symbolic byte projection exceeded its memory budget. It is excluded from the recorded results. The accepted checks use the per-iteration proof and induction above.

## Helper contracts

The driver returns arbitrary results at the arithmetic append and pop boundaries and checks every input and output link against the prescribed sequence. In particular the highest public digit must fit its declared width. Initialization of the bound supplies a symbolic encoded square. Instantiating it as the actual square requires the radix theorem and the context invariant. The group operation, padding, validator and SHAKE results are also symbolic. A wipe writes zeros. The oracle outputs used here are functional test variables with no probability interpretation. The proofs of [SHAKE equations](../keccak/README.md), [padding arithmetic](../zmod/README.md) and [sampling probabilities](../../../assurance/distributions/README.md) have separate hypotheses.
