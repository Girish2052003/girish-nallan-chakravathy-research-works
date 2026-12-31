# Write ranges in the two optimized object sets

This supplement accounts for all **232 static entries** in the [original range list](../trace/Ranges.tsv) under the contracts below. It checks where a write lands and how many bytes it can touch, including the destinations of repeated instructions and selected helper calls. The list comes from the earlier trace analysis and covers a specific subset of writes in two x86-64 builds.

| Original category | 32-bit limbs | 16-bit limbs |
|---|---:|---:|
| Dynamic store with a candidate base | 76 | 88 |
| Store with previously unknown base | 8 | 8 |
| Repeated string destination | 5 | 6 |
| Helper destination | 20 | 21 |
| **Entries covered under the stated premises** | **109 of 109** | **123 of 123** |

[Coverage.tsv](Coverage.tsv) maps every original entry to its stage and theorem. [Remaining.tsv](Remaining.tsv) has no data rows. This count refers **only to the original list**. The C and object semantics, call contracts, aliasing and other limitations at the end of this document still apply. In particular these results do not prove whole-library memory safety or constant time.

## Reproduction

Run `./check.sh` here on Linux x86-64 with Debian GCC 14.2.0-19, GNU Binutils 2.44, Python 3 and Lean 4.19.0 as in [trace](../trace/README.md). The proof imports the local [primality certificates](../../../assurance/fields), [wire codec](../../../assurance/standalone/Wire.lean) and Lean standard library. Allow several minutes. The script runs serially. It verifies source hashes, runs interpreter fixtures, rebuilds both sets with the original `-O3` C90 flags, checks the object and text hashes, runs the local C90 initializer harness, regenerates the tables and Lean inputs, invokes the kernel with warnings treated as errors and compares the recorded files. A toolchain, object or digest change calls for fresh review.

To inspect the generated Lean source and the raw records, use a fresh directory.

```sh
out=$(mktemp -d)
python3 -IBS build.py "$out" > "$out/Report.txt"
./proofs.sh "$out" > "$out/CHECKS.txt"
```

[Report.txt](Report.txt) gives the build identities, input counts, abstract execution counts and digests of the generated Lean files. [CHECKS.txt](CHECKS.txt) records the version and axiom dependencies of the proofs. [Bands.tsv](Bands.tsv) gives each modeled range. PCs are hexadecimal offsets within the corresponding object. Positions and widths are decimal bytes. Argument indices start at zero. Stack offsets are signed relative to the function's entry RSP. The generated Lean model adds 65,536 to stack coordinates. Each object and enclosing window is half open. Both endpoints in the columns for possible store starts are **inclusive**. The starts column counts distinct recovered offsets before taking their interval hull. The `caller` rows are extra helper checks, excluded from the original site totals. Some helper addresses are checked against both a named C array and a narrower maximum length. Either check can reject the run.

## Extraction and loop analysis

[build.py](build.py) matches original entries by build, symbol, offset, C line and decoded operation. It uses the original [object extraction](../trace/capture.py), [frame analysis](../trace/frame.py) and [register effects](../trace/depend.py). Every listed site must be accounted for and every generated band site must be reached for at least one abstract case. Some cases intentionally include states that need not occur in an honest execution.

[machine.py](machine.py) propagates exact integer bit strings, 64-bit pointers of the form `base + displacement` modulo 2⁶⁴, and unknown values. It keeps exact matched spill values until a conflicting write. Ordinary data and unsupported results are unknown. Recognized arithmetic handles truncation, same-base differences, masked shifts, public small division and alignment. The model cannot select an edge from an unknown condition. It explores both successors. Reverse reachability permits stopping only where no tracked site or required transition can be reached.

At joins the state includes all retained facts. Exactly repeated states can reuse their existing successors. The `append` scans run directly to completion. The analysis sometimes forgets values, including the sampler tape counter, the old validation index and flags, and outer action and field-doubling counters. This permits extra rounds or paths. The original affine pass is used as a filter at action loop heads and cannot supply a value absent from the incoming state. An unresolved watched destination, unknown length, mismatched base, missed site, out-of-range byte or exhausted exploration budget fails the check. The limits are 2,500,000 instructions per case for `append` and 500,000 for other functions. A limit never gives a successful partial result.

[contracts.py](contracts.py) supplies reviewed spans for named arrays, contexts, arguments and locals. The permitted stack area is above spill cells, child-stack space and outgoing stack arguments, and below saved registers, the return address and any API context. Leaf functions can use the 128-byte System V red zone. A repeated operation accounts for its whole forward qword range. The checker groups events by symbol, PC, object and width and emits the inclusive hull of their starting offsets.

## Machine-checked consequences

[Windows.lean](Windows.lean) checks the concrete bands by kernel reduction. `certificate` establishes object and window containment of every written byte, including starts between recovered offsets. `relocated` transfers the bounds to a non-wrapping address window. `preserves` shows that a sequence of such writes leaves any byte outside their respective windows unchanged.

For functions with stack bands, `protected_writes` checks preservation of the reserved intervals. These include the incoming return address, push destinations, the represented child stack below calls, any spill zone and the API context. Where there are spill cells, the generator also rebuilds the original `Layout` from the same register effects. `extend` checks that each stack band fits in an existing ordinary region. It proves preservation for a sequence mixing these writes with writes already permitted for the chosen spill cell. Incoming argument ranges use the separate caller disjointness contract. The original trace evidence is unchanged.

Both `ch_clear` bodies have the same ten decoded instructions. The matcher checks the entire sequence. The Lean `ClearVisit` relation models the zero-length guard, byte store, cursor increment and comparison with the end address. `clear_bounds` proves the byte bound at every visit for every base and length with `base + length < 2^64`. The converse `clear_exact` from [Widths.lean](Widths.lean) gives exactly the visited bytes. These loop proofs replace a finite band for that site.

### Reverse byte stores and wire encoding

The checker matches every decoded instruction of both `ch_write` bodies. For outputs fitting in 132 or 130 bytes respectively, `WriteVisit` tracks RAX, the descending RSI cursor and the two loop comparisons. The proof covers cursor wrap on the last pre-decrement and bounds the read of each source word. It proves the tail jump to `memset` is never taken for these lengths. The finite interpreter separately checks this property for every admitted caller length.

[Emit.lean](Emit.lean) models the data written at each destination. It assumes a stable little-endian source whose limb at index j has value `(x / 256^(w*j)) % 256^w` for word size w in bytes. Lean proves the masked shift count, the low byte of a logical shift and the two-byte build’s arithmetic shift after zero extension. The ordered stores in the model preserve memory outside the output. The resulting byte window is exactly `ChordWire.encode len x` for arbitrary initial destination contents. Decoding returns x whenever x fits in len bytes. The correspondence of the load, store and branch instructions to this model still requires correct lifting, valid non-overlapping buffers, non-wrapping address windows and the ordinary ABI.

[Arithmetic.lean](Arithmetic.lean) proves symbolic pointer arithmetic and equality rules on 64-bit words, the low-three-bit rounding formula, the rounded REP count and byte bound, the word-count expression after a successful bit scan, and the invariant for initializing a list of validation indices. These lemmas establish the stated arithmetic identities. Their use as models of decoded instruction sequences still depends on the lifting and register correspondence.

### Initializer

The prefix through the construction of `c.p` uses each production profile. The initial context-clearing REP separately uses all eight possible address residues. A control-flow check separates the prefix from the suffix at the `c.words` store, at `0x1d28` or `0x246a`. No tracked suffix site can bypass it. At a nonzero bit scan the prefix considers every possible output bit position, checking the zero extension and nonzero guard for the short limb. At the cut the interpreter requires the exact context pointer, the stack location of `z` and a word count between zero and the limb capacity. It drops other register information.

The suffix restarts from that projection for **all** such word counts, including zero as an overapproximation. The stored count is reused at its reload. The interpreter checks intervening nonspill destinations against the count field and verifies the `ch_add` destination and stack `memset` calls, relying on those callees' bounded writes and the separation of stack and context. These are storage bounds for the overapproximated suffix.

A second pass, [profilecheck.py](profilecheck.py), interprets the entire `ch_init` body through return on each production tag. It enters the pinned `ch_add` with the actual aliased source arguments, then separately interprets `ch_bits` on the resulting modulus. The pass shares the scalar frontend and adds little-endian byte memory, SSE2 operations, nonzero bit scans and a bounded zero-fill model for `memset`. It checks the context and both stack scratch areas, agreement of tracked spill reads with byte memory and resolution of every encountered condition. The concrete context address is aligned to eight. Frame actions such as pushes, pops, calls and returns remain subject to the separate frame analysis and ABI. The interpreter fails on an unresolved condition, missing ordinary data, an ordinary data access outside the modeled areas or over 4,500,000 instructions per activation.

[snapshot.c](snapshot.c) links a second rebuild of the same `field.o` after hash comparison. It executes `ch_init` and `ch_bits` natively. The checker compares all 1,376 or 1,360 context bytes and the bit count against the interpretation, then records the snapshot digest. This is a finite cross-check for the pinned binaries.

[Setup.tsv](Setup.tsv) contains all six interpreted records. [Setup.lean](Setup.lean) and generated theorems check the three tags in each mode, public sizes, exact lists of distinct odd primes, field primality via the repository certificates, order `p+1`, half-order, salt count, bit length, spare bits and active limb limits. They check `one`, `two` and `rr` against R, 2R and R² modulo p, with R equal to two raised to the active bit capacity. The stored factor satisfies `(factor*p+1) mod 2^CH_W = 0`. These proofs concern the extracted integers. The extraction itself, linkage to the correct functions and continued integrity of the context after initialization remain premises.

### Caller and recursive contracts

[HelperBounds.tsv](HelperBounds.tsv) reports additional variable lengths in the analyzed functions. Each build has 23 stack output sites from the earlier `LIMITS` table, 14 sites with output buffers supplied by callers, and the unreached `ch_write` tail. The unreached rows use zero as a sentinel for absence of a call. At all other sites the checker recovers the destination and length, checks that the original bound or actual caller capacity suffices and emits the corresponding bands. These sites partly overlap the separate variable-call transfer table. The `encrypt` ciphertext capacity comes from the caller’s context. RNG writes to the requested byte buffer are bounded by contract. The provider owns its state pointer, whose effects remain external.

[Transfers.tsv](Transfers.tsv) records the modeled requests at 19 direct calls per build. The first public quantity is the public-key width for `append`, the input length for `ch_shake` and zero for the other two helpers. The second is the output length. For `append` and `pop`, the caller must pass its own context. The interpreter checks each destination and size. Lean's `routes` matches all 57 distinct caller-site requests in each build against the 25 input tuples examined by the corresponding helper checks. The output ranges concern the byte buffer, including the accumulator for `pop`. The other `pop` result, a number, remains subject to its separate object contract.

The validation scan considers both outcomes of each seen-byte test. It checks that each new index initializes the next four-byte entry with a value smaller than the profile count. Before the root `collect` call it checks the index pointer, the seen-array pointer and the populated length. All 310 profile and nonzero-length pairs are covered. [Slices.tsv](Slices.tsv) records both recursive transfers for each parent length from 2 through 131. Each must preserve the seen pointer, pass the offset and length of the correct child slice and strictly decrease the count. Every possible leaf index from 0 to 130 is checked. The generated `recursive_collect` theorems use `Filled` and `Leaf` to derive the leaf index bound through arbitrarily nested calls. Correct preservation of the initialized array by child and helper executions remains a memory contract.

## Inputs by family

| Site family | Inputs admitted by these checks |
|---|---|
| `ch_add`, `ch_sub`, `ch_half`, `ch_mul` | Every active word count from 0 through 33 or 65 as appropriate. Other arithmetic data may vary. The checks include vector remainders and variable `memset` tails. |
| `ch_set`, `ch_scale`, `ch_div`, `ch_iadd`, `ch_isub`, `ch_norm`, `ch_inv`, `ch_leg`, `ch_bound` and `permute` | Fixed storage sizes. Numeric inputs are unknown. Execution assumes valid operations, such as a nonzero divisor. |
| `multiple` and `ch_read` | All eight residues of the destination address modulo eight. The `ch_read` input length stays unknown. Only its output writes are in scope. |
| `ch_act` | Counts 1 through 131 for the initial exponent copy, two-element helper output loops and the short-limb image copy. The later exponent update uses the three production counts. |
| `ch_valid` and `collect` | Validation counts 75, 104 and 131, index and seen arrays with 131 entries, and the child contracts above. |
| `ch_write`, `append` and `pop` | Writes use lengths 65, 97, 98 and 129. Accumulators use the matching profile's message or ciphertext length, one of 130, 194, 250, 258, 374 and 498. |
| `ch_param` | The caller passes `&c.p` to `ch_bits`. Its RAX result on the three unmodified context moduli is 520, 777 or 1030 in the concrete pass. |
| `ch_shake` | The nine input and output length pairs in `cases`, covering the three profile-specific parameter frames and the two KEM hash uses per profile. |
| `encrypt` and the three public KEM routines | The three production profiles, exact argument lengths, valid pointers and corresponding public fields whenever read. The initialized context agrees with the counts and sizes in the report. Provider and validation results can vary. The [guard checks](../guards/README.md) separately address malformed argument combinations at source level. |

## Assumptions that remain

* The GCC annotations, ELF parser, disassembler, register-effect rules, address lifting, Python exploration and mapping of object identities and sites to Lean records must be correct. Lean verifies the generated propositions. It does not interpret x86 bytes or verify the Python implementation.
* The System V AMD64 ABI applies with valid stack, red zone, returns and saved registers, public parameters in the modeled registers, a clear direction flag and no faults. Modeled objects and stack regions have enough address space without wrap. The caller supplies live, properly sized, initialized objects with the required separation, including separation from protected caller state, callee frames and immutable context fields.
* The entropy provider and other callees honor their ABI, memory and output contracts, including the standard destination result of `memcpy` and `memset`. A field-output helper writes at most its specified number of 132-byte or 130-byte numbers. Calls preserve unrelated memory, including the caller's live spills and the validator's index array. The proofs of finite helper input coverage do not establish all of these effects.
* The original trace premises still apply. This supplement covers the identified write sites. Read safety, C semantics, translation and linkage, actual instruction-level refinement, cache and speculative effects, timing, other side channels and the KEM's security claims require separate evidence.
