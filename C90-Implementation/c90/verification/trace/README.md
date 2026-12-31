# Optimized object trace certificates

The result is a **conditional equality of execution traces** for dependency models generated from two particular x86-64 builds. Lean checks the edge invariants and theorems about their consequences. The extraction, ABI, memory and helper contracts below connect those models to the object code. There is no verified x86 decoder, proof of compiler correctness, whole-library constant-time guarantee or hardware timing result here.

The older [scalar screen](../binary/README.md) records two unresolved branches and a general spill-preservation assumption on different `-O2` objects. This directory uses the Makefile's `-O3` compilation of the five library units, with the usual 32-bit limbs and with `-DCH_SMALL` for 16-bit limbs. The `-O3` compiler inlines the sampler and changes the relevant branches. Each object set has its own certificates. They cover all emitted functions, including public setup, validation and recursion. No test-only profile is enabled.

## Reproduction

Run `./check.sh` here on Linux x86-64. The reference tools are Debian GCC 14.2.0-19, GNU Binutils 2.44, Python 3 and Lean 4.19.0 with its standard library. The compiler and binutils are taken from `/usr/bin:/bin`. The script checks all eight C source and header digests, runs 25 synthetic positive and negative checks, compiles both object sets, compares the full reports, and replays the Lean proofs with warnings treated as errors. Give it several minutes on a busy machine.

To inspect the generated proof inputs, use a fresh directory.

```sh
out=$(mktemp -d)
python3 -IBS run.py "$out" > "$out/Report.txt"
diff -u Report.txt "$out/Report.txt"
diff -u Ranges.tsv "$out/Ranges.tsv"
./proofs.sh "$out" > "$out/CHECKS.txt"
diff -u CHECKS.txt "$out/CHECKS.txt"
```

[Report.txt](Report.txt) pins the original object hashes, text hashes, input table and all fifteen generated Lean file hashes. [CHECKS.txt](CHECKS.txt) records the Lean version and dependency reports. Lean uses kernel reduction for the concrete checks. Each chunk has at most 64 edges. The theorem `checked_append` joins them without dropping cross-chunk edges. The result includes a theorem per function and build, without storing megabytes of generated numeric literals. A changed toolchain, flag set, object, site table or proof input requires a new review.

## Measured coverage

| Static quantity | 32-bit limbs | 16-bit limbs |
|---|---:|---:|
| Emitted functions checked | 45 | 45 |
| Reached instruction sites | 7,057 | 7,541 |
| Unreached padding instructions | 95 | 94 |
| Certified edges, including return and tail exits | 7,434 | 7,931 |
| Conditional jumps | 377 | 390 |
| Explicit data-address sites | 1,925 | 2,039 |
| Implicit stack observations | 658 | 656 |
| Indirect callback sites | 2 | 2 |
| Internal call or tail sites | 296 | 296 |
| Sites with repeated string operations | 24 | 24 |
| Of those, fixed base and immediate repetition count | 19 | 18 |
| Checked SHAKE lane store offsets | 12 | 12 |
| Checked two-element action stores and helper outputs | 26 | 26 |
| Fixed spill cells | 160 | 171 |
| Spill writes | 223 | 237 |
| Invalidations of other overlapping cells | 24 | 28 |
| Explicit source premises | 109 | 110 |
| Additional unresolved observation dependencies under these premises | 0 | 0 |

Counts are static sites, with several categories possible on one instruction. The frame depth column excludes red-zone use. The spill zone is a half-open interval relative to the function's entry stack pointer. The output also counts shift, division, bit scan and bit-index dependencies. The address count excludes `lea`, which computes a value without accessing memory. The unobserved values include the data being loaded or stored, return codes delivered to the caller, random bytes and secret key bytes.

## From objects to obligations

1. [capture.py](capture.py) compiles each ordinary object and separately emits annotated GCC assembly with temporary labels. It checks equality of the allocated ELF sections and relocation targets between the two assembled forms. Object disassembly must account for every text byte in order. Decoded instructions are matched to labels and GCC comments, including `%sfp` markers. The disassembler, ELF parser and the meaning of annotations remain trusted.
2. [frame.py](frame.py) checks successor offsets, reachability except for padding, a unique stack height at every join, call alignment, balanced exits, red-zone limits for spill locations, nonzero guards before bit scans and the stack argument at each seven-argument `collect` call. It rejects a collision between the spill zone and an ordinary fixed stack reference, a taken stack address, a push/pop or the child stack below a call.
3. [depend.py](depend.py) computes a fixed point across both successors of every conditional branch. It tracks three slices of each general-purpose register, one value per XMM register, four flags, and fixed-width spill cells. Each cell starts unknown. Partial writes keep the other slices, a 32-bit register write defines the high bits by zero extension, and overlapping spill writes invalidate other cells. Caller-clobbered values and ordinary data reads default to unknown. The analysis watches all register arguments marked public, the outgoing seventh argument, effective address components, branch flags, call targets and the operands listed above. Unsupported operations and missing symbols fail the check.
4. [certify.py](certify.py) first derives every unknown source reaching any observation. That set must match the reviewed [Inputs.tsv](Inputs.tsv) exactly, including each site, operation, C line and GCC note. A second analysis uses only those premises in addition to the ABI and constant-data rules. Any remaining dependence stops generation. An unknown source never becomes public just because a branch needs it.
5. [provenance.py](provenance.py) separately propagates argument identities and signed constant displacements through copies, pointer arithmetic, spills and joins. It checks all 36 fixed profile loads, 155 context-argument transfers and four scalar-argument transfers per build. It checks that the sampled bound byte is at the output address passed to `append`, the recipient key enters `ch_read` and the expected validation chain, and the ciphertext copy goes through the three `pop` calls before validation. Compiler checks fix ABI member offsets and object sizes. A dynamic displacement keeps a candidate base only. Its extent remains a premise.
6. [fixtures.py](fixtures.py) includes negative tests for unknown branches, addresses, shifts, counts, divisions, calls, partial registers, loop and join effects, overlapping spills, uninitialized slots, stack changes, unguarded scans and unsupported instructions.

## What Lean proves

[TraceContract.lean](TraceContract.lean) defines a graph whose vertices contain an object offset and a mask of facts that must agree in the two runs. For each arc, the kernel checks that all observation and public-computation inputs are covered by the incoming mask, that produced facts belong to written locations, and that every required successor fact is either preserved or newly established. Two outgoing arcs of a branch observe the same incoming flag dependencies. An exit at offset `pc` uses a local terminal label `0x100000 + pc`. Return addresses and ABI continuations must be public and intact.

`Safe` states that any finite run in this model has a matching trace for arbitrary changes to private values, given the same incoming public facts and public environment. It covers cycles without a loop unrolling bound. [Refinement.lean](Refinement.lean) adds `Compares` for *two given* instrumented transition systems, possibly with different hidden states. Each system must separately satisfy `Models`. At each represented step, its observed next label and samples must be functions of the certified projection, its designated public outputs must follow the stated input projection, and it must preserve untouched locations. Only the first system needs an explicit path through the certificate. The theorem derives equality of the two event lists for that many steps. It does not derive these local instruction semantics from raw x86 bytes.

[Calls.lean](Calls.lean) and [Nested.lean](Nested.lean) compose those local traces. For each of 592 internal calls and tail transfers across the two builds, Lean checks that the caller observation mask covers the target register signature. The register transfer model subtracts eight bytes from the incoming stack pointer on CALL and preserves it on a tail jump. Generated files give each of the 45 symbols a positive ordinal in lexical order. The zero ordinal denotes no modeled internal call. The direct target and tail flag come from the decoder.

The generated `nested_32` and `nested_16` theorems give equality of complete, finite traces, including recursive activations, in the corresponding library models. At a call the parent step records the local continuation label. A child entry marker, its own events and a closing marker precede the remaining parent events. `simulate_nested` constructs the second completed execution from the first and `deterministic` gives uniqueness of its trace. No recursion-depth bound is used.

The composition hypothesis `Implements` is local to each runtime. It includes `Models` and `Route`. At each internal transfer the runtime must enter the indicated symbol with the ABI arguments and a valid state. A child's public environment, including any public pointee contents or stack arguments, must be determined by the parent public environment, local step count, site and observed values. The proof checks equality of the register projection and derives equal child event lists. The supplied caller transition must correctly summarize the child's return effects. Showing that an actual linked execution satisfies those contracts is still required.

[SpillLayout.lean](SpillLayout.lean) proves byte preservation across any sequence of stores contained in the permitted regions or explicitly accounted for by spill invalidations. Generated addresses use the bias 65,536 relative to entry RSP. The child stack is represented by its intersection with that coordinate window. Each relevant function has a concrete certificate for spill layout and a second one for ordinary stack destinations, including fixed helper output ranges. Each API wrapper also has a certificate for the whole initialized context against those fixed writes, direct spill stores, pushes and child-stack ranges. The initializer's own output is excluded from that post-initialization claim.

[Footprints.lean](Footprints.lean) checks forward qword repetitions, the two-element action setup and SHAKE lane placements. For fixed-count REP, the analyzer recovers the last straight-line definition of ECX, checks all destination bytes and advances the implicit cursors. [pairproof.py](pairproof.py) verifies the two strides and the comparison before the back edge. Its generated certificates cover the 24 explicit stores and two field-operation outputs at both offsets of the loop. [laneproof.py](laneproof.py) extracts the address arithmetic for the 12 stores in the SHAKE lane permutation, retaining 32-bit and 64-bit truncation and the compiler's multiply-and-shift expressions. At every reachable counter value from 0 to 4, Lean checks equality with the source index and placement within the 400-byte array. The instruction lifting, register initialization and CFG guard checks remain part of the Python trust boundary.

[SamplingO3.lean](SamplingO3.lean) models the seven unsigned `JA` comparisons and the final `SBB` and `ADD` pair. `choice_exact` proves the mask equals the [source sampling model](../control/Sampling.lean) for every byte, including zero. `profile_trace` gives identical comparison traces for equal-width encodings of the same squared public bound. The matcher checks the thresholds, all eight exits, the join and the preceding load at offsets `0x111f` through `0x1175` in both `chord.o` files. `provider_status` proves the `TEST EAX,EAX` zero flag depends only on success versus failure. The two successful callbacks may return different nonzero integers. Neither callback's generated bytes need to agree.

## Public inputs and remaining contracts

`SIG` and `EXTERN` in [depend.py](depend.py) enumerate register and incoming stack arguments. A public pointer means its address agrees. The bytes behind it may still be private. The scalar inputs to `ch_set` and `ch_select` that can contain secrets are private. Public arguments require equality of the modeled register slices, including any ABI padding bits read by the model. The two runs use the same public profile, lengths, pointer placements, code layout, caller continuations, public recipient key or received ciphertext as appropriate, and callback success/failure sequence. All initial API objects must be valid, initialized where read and disjoint as specified in the header.

| Site class in Inputs.tsv | Required equality or interpretation |
|---|---|
| `profile`, `prime` | Initialized context fields and in-bounds public degree table entries |
| `initialization` | Public profile setup, sizes and setup status |
| `public-scalar` | Profile exponents and public validation or schedule scalars at the identified uses of bit reading and division |
| `rotation` | Read-only SHAKE rotation counts |
| `recipient-key`, `ciphertext`, `validation` | Only public received data and deterministic validation intermediates, including recursion results |
| `bound-byte` | The first byte written by the public squared-bound construction |
| `provider-status` | The zero flag of the callback result test, with no equality requirement on nonzero words |
| `destination` | The standard returned destination pointer of `memcpy` or `memset` |

The [range obligations](Ranges.tsv) make the residual alias and bound assumptions visible. An observation can have a public address while its memory safety remains unproved. Each listed store must stay within the intended ordinary object, outside protected spills, saved return state and immutable contexts. Repeated operations require the whole range. Helper rows identify the output argument by zero-based index.

| Unresolved range category | 32-bit limbs | 16-bit limbs |
|---|---:|---:|
| Dynamic displacement with a candidate base | 76 | 88 |
| Explicit store without a resolved base | 8 | 8 |
| Repeated string destination | 5 | 6 |
| Helper output with a dynamic or unknown base | 20 | 21 |
| Total listed obligations | 109 | 123 |

In each build the separate footprint pass also checks 179 fixed-size helper outputs on the local stack, 27 immediate wipe lengths and 23 upper bounds from `LIMITS`. Those bounds rely on the indicated profile and source capacities. The pass treats 40 helper outputs as writes through incoming pointers subject to the caller's object contract. `effects` specifies helper output arguments and widths. The analyzer trusts that each helper writes only its declared objects, that all dynamic lengths obey their contracts, and that ordinary pointer and index arithmetic stays in range. The table covers remaining write locations in this pass. It is not a full inventory of read safety, possible C undefined behavior or all memory obligations.

A whole-program result would additionally need verified translation and linkage, discharge of the local `Models` and `Route` obligations including pointee and helper contracts, and appropriate proofs for external code. Require ordinary System V AMD64 operation, a clear direction flag, intact stack and red zone, valid constant sections, no unexpected interposition, and correct bounded behavior by the entropy provider and C library. No claim is made for different compilers, linked executables, the single-file build, hardware fault behavior, operand-dependent latency beyond the listed observations, caches, speculation, power, security levels or cryptographic hardness.
