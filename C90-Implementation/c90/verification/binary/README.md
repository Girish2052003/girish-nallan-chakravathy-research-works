# GCC x86-64 dependency screen

This is a new static review of two **specific** scalar builds, using 32-bit and 16-bit limbs. It reports dependencies in relocatable objects. It supplies no whole-library or machine-level constant-time guarantee.

Run `./check.sh` here on Linux x86-64 with Debian GCC 14.2.0-19, GNU objdump 2.44, Python 3 and standard shell utilities. The check pins all eight source and header digests, builds temporary objects in both limb configurations, records each object's SHA-256, and compares the complete analysis with `Report.txt`. A matching report includes the unresolved sites. For another toolchain, `python3 -IBS audit.py` prints its report if the disassembly and layout are supported. Any compiler or code change requires a fresh review.

The flags in the report select `-O2`, frame pointers, scalar integer code, no inlining, no sibling-call optimization, and restricted interprocedural transformations. This lets the analysis retain function boundaries and simple calling conventions. The report does not transfer to the Makefile's default `-O3` build, to the single-file build, or to binaries after linking.

## Reading the result

The report covers 66 function bodies in each build. It explicitly excludes `ch_init`, `ch_get_sizes`, `ch_valid`, `ch_bound`, `collect` and `unpack`, which run on public parameters or public received data under the policy below. The untrusted-input validity and safety of these routines are separate questions. External code and the entropy provider are outside the instruction analysis.

The main pass found no unresolved effective-address dependency under its spill and input assumptions. Two conditional jumps in each `chord.o` need source-level justification. They remain visible as `REVIEW` entries, with the preceding instructions.

| Function | 32-bit limbs | 16-bit limbs | Manual interpretation |
|---|---|---|---|
| `draw_message` | `0x6e7` | `0x6c7` | GCC compares the shifted mask with a stack byte. Source review identifies this byte as `bound[0]` from the profile's public sampling bound. The analyzer cannot infer the contents written by `append`. |
| `ch_encaps` | `0x1321` | `0x1301` | GCC compares the result of `draw_message` to −2. The success bit can depend on the sampled bytes. Equality to −2 tests the separate provider failure outcome. This interpretation requires a public provider status and the source-level three-way return contract. |

The neighboring `control` proofs formalize the sampling and failure distinctions in a hand-written value model. The local branch refinements below record precisely which additional premises are used.

`insn` and `edges` count reached instruction sites and intraprocedural control-flow edges. `jcc`, `mem` and `rep` count distinct conditional jump, explicit data-address and repeated string operation sites. The screen also checks stack address registers, indirect call targets, public register arguments, shift counts, bit scan operands and division inputs. `unknown` counts distinct unresolved site and observation pairs. A site may have several obligations.

The second pass removes **all** fixed frame-slot recovery, including ABI stack arguments and frame-based public context fields. `strict-unknown` and the following hexadecimal object offsets show the additional uncertainty. These are review obligations, not measured leaks.

## Method and assumptions

- The decoder consumes GNU objdump Intel syntax and relocation annotations. Branch targets must be direct and local. The supplied fixtures test loop convergence, joins, secret payloads, indices, calls, arithmetic and unsupported instructions. The script rejects unsupported reachable operations, missing symbols, unknown callees and unexpected layouts.
- The worklist follows both edges of every conditional jump to a fixed point. Each register, modeled low byte, flag dependency and tracked spill is public, unknown, or a public address for public contents. Joins keep only information established on both incoming paths. Unknown flags at a conditional jump produce a review item. The analysis does not prove that the two paths rejoin without revealing the choice.
- The System V AMD64 integer ABI and well-defined stack discipline are assumed. Arguments, return classifications and excluded calls are explicit in `audit.py`. Pointers, lengths, profile fields, schedules, SHAKE rotation counts and scalar multiplication bit strings are public. `ch_bits`, `ch_at` and `ch_div` require public operands in these uses. Data loads default to unknown, including secret keys, random bytes, exponents, coordinates and state lanes. The public-key checks in `ch_encaps` use public data. Secret scalar inputs are listed separately in the register contracts. The register checks at a call establish address or scalar status only. Pointee classification is a caller obligation.
- The main pass tracks direct, exact-width frame stores and invalidates overlapping fixed slots. It assumes such spills are not modified through aliases, indexed stores, repeated copies or callees between a modeled write and reload. API context offsets were reviewed at `rbp−0x590` and `rbp−0x580` respectively. The compiler checks the context size-field offsets and the intended limb width. Incoming stack arguments on these API calls are public. The no-spill pass removes these particular assumptions at the cost of precision.
- Assume valid objects, public pointer placement, bounded accesses within the intended regions, correct ABI preservation, correct helper and external contracts and ordinary return addresses. The report models neither cache, speculative, variable-latency, fault, power nor other hardware channels. The custom analyzer and manual annotations are review tools, with no machine-checked proof of their own soundness.

## Local proofs for the two review sites

Run `./check-branches.sh` with Lean Std 4.19.0 on PATH. The script replays the object audit, matches the two `chord.o` hashes to the report, checks the ABI member offsets used in bound construction, compares the normalized instructions with `Slices.txt`, then compiles `Control.lean`, `Sampling.lean` and `Branches.lean`. `Branches.checked.txt` records the execution. The original dependency report is retained unchanged.

`Slices.txt` records offsets relative to each function. The `draw_message` loop loads the high byte at `rbp−0x336`. Its `jb` at offset `0xa7` observes unsigned borrow after a logical right shift and comparison. `counter_step` verifies the nonwrapping decrement for both positive counters through 256. `jb_iff` and `mask_exact` prove that the nine-step loop returns the C model’s top mask for every possible byte, including zero. `mask_trace` proves identical `jb` and counter `jne` outcomes when the two fixed-width bound buffers both encode B² for the same B. The proof derives equality of the bound bytes from equality of their big-endian values.

On normal progress, `r12d` starts at zero and accumulates the bitwise OR of the one-bit `below` results. A failed provider call sets `eax` to `0xfffffffe` before returning. `returnLoop_refines` relates these alternatives to the selection model. The `je` in `ch_encaps` at offset `0x151` observes the zero flag from subtraction of `0xfffffffe`. `comparison_exact` identifies its outcome with failure of at least one requested entropy read. `slices_equal` proves equality of the two modeled observations for any two 256-entry tapes with the same provider failure predicate and the same encoded public bound. The selected bytes and eligibility bits may differ.

These are local value proofs. They assume the actual stack byte belongs to the correctly constructed bound, the ABI and helper contracts hold, each `below` result is a bit describing the masked candidate, and the callback statuses have the stated public interpretation. The assembly-to-model correspondence is reviewed manually and guarded by exact block checks. Neither the Python matcher nor an operational x86 instruction semantics is verified by Lean. Equality of the aggregate provider failure predicate suffices for the final `je` alone. Equality of the provider’s full sequence of success bits is required to compare earlier retry-loop control flow.
