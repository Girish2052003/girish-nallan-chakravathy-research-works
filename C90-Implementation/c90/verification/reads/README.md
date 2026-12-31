# Read bounds and public data in the optimized objects

This supplement inventories loads in the two [trace](../trace/README.md) builds and adds Lean proofs about their byte windows. It checks which loads can supply the public metadata used in the trace argument. It reuses the call and input contracts of the [write analysis](../ranges/README.md). These are **conditional object-level results**. A proof about a window requires the actual instruction to perform the modeled access in that window.

| Static sites in [Loads.tsv](Loads.tsv) | 32-bit limbs | 16-bit limbs |
|---|---:|---:|
| Fixed operand and extent | 1,145 | 1,185 |
| PC-relative constant | 10 | 10 |
| Variable, explored paths | 195 | 220 |
| Variable, guarded unsigned index | 2 | 2 |
| Variable, recursive table index | 2 | 2 |
| Variable, unreached vector tail | 11 | 11 |
| **Total** | **1,365** | **1,430** |
| Additional direct buffer-reader calls in [Readers.tsv](Readers.tsv) | 13 | 13 |

Counts refer to instruction offsets. They are independent of how often the CPU executes the instructions. The two builds have 210 and 235 variable sites respectively. The inventory includes read-modify-write operands, fixed spill reloads, POP and RET stack reads, REP MOVS sources and the seven direct `memcpy` source spans per build. A POP may discard a stack word. Its address requires checking even when its value is unused. Each REP source accounts for the complete forward range. The 13 extra calls cover all seven `ch_write` number inputs, three `ch_read` byte inputs and three `ch_shake` byte inputs per build.

## Reproduction

Run `./check.sh` here on Linux x86-64 with Debian GCC 14.2.0-19, GNU Binutils 2.44, Python 3 and Lean 4.19.0. As in the original trace checks, GCC and Binutils are taken from `/usr/bin:/bin`. The Lean files import the local proofs and the standard library. The serial check takes several minutes. It verifies source and evidence hashes, tests synthetic positive and negative cases, rebuilds both sets of five `-O3` C90 objects, compares object and text hashes to the trace record, reads ELF relocations, runs the native profile harness from [ranges](../ranges/snapshot.c), regenerates the data and Lean modules and checks them against the recorded outputs. It treats Lean warnings as errors and runs the [internal argument checks](arguments/README.md) after the core load checks.

For inspection, keep the generated Lean modules in a fresh directory.

```sh
out=$(mktemp -d)
python3 -IBS run_reads.py "$out" > "$out/Report.txt"
./proofs.sh "$out" > "$out/CHECKS.txt"
```

[Report.txt](Report.txt) records object identities, case counts, interpreter step counts and the hashes of all generated data and proofs. [CHECKS.txt](CHECKS.txt) gives the Lean version and axiom dependencies. A changed toolchain, object or digest requires a new review. This run consumes specific hash-matched [ranges](../ranges) and [trace](../trace) records. Use the respective `check.sh` scripts to replay those analyses separately.

## Extraction and footprint proofs

[inventory.py](inventory.py) enumerates instructions on the decoded control-flow graph of each emitted symbol, including conditional paths. It omits LEA and pure destinations. It uses the original call model, stack depths, exact argument displacements and fixed-width spills. [public_sources.py](public_sources.py) checks the relocations and target section characteristics for every RIP-relative data reference. [Constants.tsv](Constants.tsv) records ten direct loads and three LEAs per build. The LEAs in `permute` locate the round constants and rotation table. Calls to external functions use the same ABI and helper contracts as the write analysis.

[engine.py](engine.py) observes the pre-instruction state of the [shared interpreter](../ranges/machine.py) at the remaining dynamic loads. It uses the matched ELF positions to interpret the three SHAKE LEAs. It requires a resolved region, signed displacement and length at each represented access. A length of zero reads no bytes. Unknown conditions explore both successors. Widening, joins and the 500,000 and 2,500,000 instruction limits work as described in [ranges](../ranges/README.md). Exceeding a limit is an error. At the initializer cut the checker additionally requires RDX to point 128 bytes into the context modulus.

Inputs are the families in the write analysis, with these details for reads.

* `ch_read` uses each input length from 0 to 129. `ch_write` uses the admitted lengths 65, 97, 98 and 129. Its source is one entire number for the caller check.
* The exponent copy in `ch_act` is checked at counts 1 through 131. The subsequent scans use the three production counts. `ch_valid` uses those counts. The recursive child inputs cover all sizes 1 through 131.
* The arithmetic scans include 0 through 33 or 65 active words as applicable. `ch_lt`, `ch_cmp`, `ch_bits` and `power` use fixed number capacities and unknown numeric data. The nine input and output length pairs of `ch_shake` cover its three uses per profile.
* KEM inputs use the exact profile lengths, valid buffers and pointers. The bounds apply even when data are arbitrary in the model. The [guard checks](../guards/README.md) separately address malformed argument combinations at C source level.

[limits.py](limits.py) assigns the recovered offsets to reviewed objects. For the API and validation stack frames, most fixed locals have the coarser `local storage` window. Dynamic locals have named windows, including active buffer lengths in the sampler, parser, action and comparison. Some names describe physical storage rather than a C expression. An incoming number occupies 132 or 130 bytes. A context occupies 1,376 or 1,360 bytes. The local window is below saved registers. Leaf code can use the 128-byte System V red zone. Stack arguments, the saved return address and spill cells have separate checks.

[Bounds.tsv](Bounds.tsv) contains 4,490 descriptors across the two builds. PCs are hexadecimal offsets within an object. Lengths and positions are decimal bytes. Argument positions start at zero. Stack offsets are signed relative to entry RSP. The generated Lean model adds 65,536 to stack coordinates. Each object and enclosing region is half open. Possible starts run from `first` to `last` **inclusive**. The `starts` column counts the distinct recovered displacements before taking this interval hull. [Read.lean](Read.lean) checks every represented byte against both windows and proves that a valid enclosing address prevents wrap. Aligned SIMD operations additionally use the required base residue and equal start residues modulo 16. The checker verifies this residue for the recovered starts.

[gates.py](gates.py) handles three special cases.

* `guarded_word` models the unsigned JA guard, 32-bit truncation and right shift in `ch_at` and its inlined copy in `power`. The matcher checks the decoded block, reaching base register and absence of other entrances.
* `selected_32` and `selected_16` cover the recursive product indices in `collect`. Each build has both child slices for every parent size from 2 through 131. They must match the [earlier records](../ranges/Slices.tsv). The matcher checks both indexed load blocks. Given the initialized index prefix and its preservation, the proofs cover any depth of recursive descent, every index in the current slice, the four bytes of its selected active prime and the bound of its seen entry.
* [Skipped.tsv](Skipped.tsv) identifies seven `ch_decaps` and four `ch_act` vector-tail loads absent from the explored production paths per build. `skipped_tails` proves the profile remainder inequalities. Unreachability in the object depends on the CFG and path analysis. Lean does not infer reachability from the machine bytes.

## Sources for the trace model

[Sources.tsv](Sources.tsv) classifies every `:memory` entry in [Inputs.tsv](../trace/Inputs.tsv). Each build has 81 such entries. There are also 28 and 29 non-memory inputs in the earlier report. Those include callback status, public validation decisions, return values and destination pointers. This supplement does not discharge those inputs or change the earlier trace premises. In particular a public address alone is insufficient to infer equality of the loaded values.

| Status | Sites per build | What is checked and what must still hold |
|---|---:|---|
| `metadata` | 39 | Exact field value for an initialized context along a modeled API or internal route. The setup bytes and allowable writes must match. |
| `degree` | 7 | Exact active prime for a valid aligned index in the same context. The caller must reach the indicated index in the correct profile. |
| `rotation` | 5 | Exact rotation for an aligned word of the matched SHAKE table. Linkage must preserve the read-only bytes. |
| `settled` | 5 | Earlier modulus and word-count reads agree with the corresponding bytes in the completed setup. This uses the final snapshot and preservation through all subsequent writes. |
| `scalar` | 6 | Words of the admitted integer, including the original word before each in-place division store. The number must be public in its calling context. |
| `quotient` | 5 | Bytes following three radix divisions on the received public ciphertext, conditional on the helper contracts. |
| `draw` | 1 | First byte of the public encoded squared bound, conditional on the helper contracts. |
| `comparison` | 3 | Limbs of the squared validation operand and four times the modulus, conditional on the earlier arithmetic models. |
| `seen/index` | 5 | Active array bounds and paired selection under identical previous marks, with the modeled initialization, scan, writes and preservation. |
| `skipped` | 5 | Unreached ciphertext tail sites in the production cases, included in [Skipped.tsv](Skipped.tsv). |

Row indices in the following tables are zero-based, local to the function and build, in the order of [Bounds.tsv](Bounds.tsv). Several descriptors can refer to one instruction, for example the three entries for a profile-dependent array length.

### Profile, table and initializer reads

[PublicData.lean](PublicData.lean) checks eight metadata fields and all 75, 104 or 131 degree words in each 576-byte public header by little-endian extraction. The extracted profiles satisfy the [setup checks](../ranges/Setup.lean), including the exact prime lists, field primality, bit and word counts, wire lengths and arithmetic identities. The native harness recomputes all context bytes and matches each digest to the [earlier initializer record](../ranges/Report.txt). The proof checks the recorded values. It requires the execution being studied to initialize the same bytes. This includes any padding used in the header representation.

[Stability.lean](Stability.lean) checks [Directory.tsv](Directory.tsv) against the actual per-function lists. For matching offsets in the descriptors, agreement on just the selected 576-byte context prefix or 100-byte SHAKE rotation table suffices for equality of the extracted value. [Rotations.lean](Rotations.lean) identifies each aligned load with one of 25 rotation counts in `.rodata[384,484)` and checks every count is below 64.

[Header.lean](Header.lean) treats the stack as byte storage. After successful initialization, any sequence of allowed writes preserves the API context. The concrete frame certificates combine the fixed destinations and helper outputs from the trace model, spills, pushes, represented child stacks and the additional stack windows in [Bands.tsv](../ranges/Bands.tsv). [bindings.py](bindings.py) checks that the success edge of the `ch_init` test dominates the 16 API metadata reads per build. The generated theorems identify their values with exact profile fields. Five are in `ch_keygen`, six in `ch_encaps` and five in `ch_decaps`.

[Routes.tsv](Routes.tsv) lists all 155 direct context transfers per build, including tail calls. Three calls to `ch_init` and its internal addition are marked `setup`. For the other 151, [forward.py](forward.py) recovers the first argument from the affine register state. API transfers must be dominated by successful initialization. [Routing.lean](Routing.lean) checks API stack positions and subsequent argument displacements and proves that a traversal of any length, including self-recursion, delivers the original API context coordinate. [Paths.lean](Paths.lean) checks a [witness path](Reach.tsv) from an API to each of the nine consumer functions. These are paths in the static graph. Their runtime branch conditions need not be simultaneously satisfiable.

The `via_ch_...` theorems combine the path, frame, profile and load certificates. Each recorded internal metadata or active-degree load reads the identified cell under the stack-write, activation, offset and initialization premises. This covers the other 23 metadata instructions and all seven degree instructions. The result requires actual transfers and intervening effects to follow this model, including separation of a callee's storage from the initialized context.

For `ch_init` itself, [finalize.py](finalize.py) walks all CFG successors of the [five setup reads](SetupReads.tsv), separately for the modulus and word count. It also includes the internal addition when checking the word-count region. [Later.tsv](Later.tsv) lists the reachable ordinary writes, including calls and the variable ranges supplied by the [write analysis](../ranges/README.md). [Finalize.lean](Finalize.lean) checks that all modeled subsequent context writes preserve the respective field. Thus if setup reaches its recorded final field values, each earlier monitored load gives the corresponding bytes. [During.lean](During.lean) applies that reverse argument to the word-count read by the initializer's own addition, using its matching context argument. This reverse argument requires successful completion and the same final values. It neither derives that completion nor assumes those fields were already final on entry.

### Public numbers and validation

[DataUses.tsv](DataUses.tsv) identifies the affected windows for [readers.py](readers.py). [Scalars.lean](Scalars.lean) checks the selected words of `ch_bits` and `power` against the public scalar supplied by the caller. The Python check requires that stores and known `ch_mul` destinations before those reads use local stack storage. The scalar must be separate from that storage and preserved by helpers.

Both `ch_div` instruction sequences are matched in full, ignoring padding NOPs. The modeled cursor begins 128 bytes into the argument. Each step reads the current word, saves the cursor, decrements by two or four bytes, writes back via the old effective address, and continues only if the saved cursor differs from the base. `in_place` proves that every such read supplies the corresponding **original** word, for arbitrary values written by preceding steps. It handles the 64-bit wrap of the final cursor decrement. This is a read-preservation result. The division still needs a nonzero public divisor and valid arithmetic.

[Validation.lean](Validation.lean) models the initialized `seen` bytes and the `indices` scan. Under the same prior sequence of marked indices, the active seen prefix agrees. Filtering produces the same length and the same initialized array prefix even if the two scratch arrays had unrelated stale contents. The pair of recursive views must start at the same element offset and have the same count. `coupled_indices` then gives equal selected indices and equal four-byte loads if physical storage represents those arrays. The scan uses the earlier `Filled` relation, and the recursive bounds use the exact slice lists. The Python checks include the zero fill and the single-byte mark. The actual history of marks must still follow from deterministic validation of the public input and the helpers' effects.

For the three terminal comparison loads in `ch_bound` the checker verifies that no subsequent instruction in the activation writes the operand buffers. The supplied arithmetic states must correspond to [schoolbook squaring](../limbs/Schoolbook.lean) and [scaling](../limbs/Scalar.lean). The generated theorems then extract the selected limbs of the true square and of four times the modulus. The latter requires that the scaled value fit. This does not derive the preceding computation of the validation operand or its call-site equality.

### KEM helper outputs

[Sequences.tsv](Sequences.tsv) records the helper arguments recovered for each admitted profile. It reports the primary stack buffer and length and the secondary digit position where applicable. [callproof.py](callproof.py) checks the straight-line call blocks, addresses, context, sizes and absence of an entry to the monitored reads that bypasses the sequence. It checks other destination spans against the temporary region. [BufferUses.tsv](BufferUses.tsv) links the reachable reads to those buffers.

[BufferSites.lean](BufferSites.lean) imports the [radix byte loops](../radix/CallModel.lean). The generated proofs check that the radix dimensions and word widths apply to each snapshot. Under the stated byte-buffer representations and helper behavior the following hold.

* For any received ciphertext of the profile length, the three `pop` operations leave the big-endian encoding of its unsigned value divided by the cube of the public radix, rounded down. The load theorems extract the exact bytes of that quotient in the little-endian order of the machine operand. Permitted writes after the third pop preserve the result.
* The sampling prefix is initialized to zero, filled with the public radix by `ch_write` and passed to `append` with the zero digit. The selected byte equals the first physical byte of the big-endian encoding of the squared radix.

Here the radix is `c.half`. The proofs use the actual loop models in these postconditions. The statement that the decoded calls and their surrounding code supply those model outputs at the recorded addresses remains a refinement obligation.

## Internal caller contracts

The [argument supplement](arguments/README.md) checks all 296 direct internal transfers per build. Its fixed-capacity theorem covers 730 pointer positions and propagates the corresponding storage obligations along nested calls. It separately checks 523 size and address cases for 66 variable-size pointer positions. Both results require actual arguments and active lengths to follow the modeled routes. They concern accessible storage, with initialization and correct object identity still required.

## Trust boundary

* The ELF parser, GCC annotations, disassembler, register and memory rules, Python exploration, transfer extraction, source-to-object mapping and construction of the Lean inputs remain trusted. Lean verifies the generated propositions by kernel checking. There is no verified x86 decoder or compiler in this package.
* Assume the ordinary System V AMD64 ABI, valid return state, sufficient stack and red zone, correct alignment, clear direction flag, no faults, and valid non-wrapping address intervals. Linkage must preserve the contents and placement assumptions of referenced constants, including any merging of constant sections. Distinct objects have the separation required by their contracts. Callers must supply live readable bytes where required.
* Callees, including the entropy provider and C library, must preserve unrelated storage and satisfy the stated memory, output and deterministic public-input contracts. The earlier trace and write premises continue to apply. The model covers the pinned relocatable objects. Instruction fetch, the dynamic linker, interposition, external helper internals and unrelated compiler builds are outside its scope.
* A bounded physical stack access does not prove that the correct logical C subobject is initialized or that the source has defined behavior. These results do not prove whole-library memory safety, refinement of all compiled operations, constant time on a CPU, protection against speculative, cache or physical observations, or cryptographic security.
