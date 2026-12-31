# C90 verification ledger for SG-DIFRA Chord KEM v1

The checked claims concern a bounded research implementation and the mathematical programs listed below. The five core C translation units and the earlier checked interface are unchanged from [0fca126](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/0fca1267925519abd67deeca60455886b209dd85). The additional [C90 tape interface](c90/tape/README.md) fixes the entropy reader inside the checked call. It leaves keys, ciphertexts, public profile numbers and shared secrets in the same format.

**Use the scope column when interpreting a successful proof.** A verified loop invariant, a theorem about a mathematical action, a trace certificate and an exchange with published bytes answer different questions. Their combination still requires the implementation and model correspondences described here. The detailed counts and input digests are in the [inventory](evidence/inventory.txt) and the [publication manifest](SHA256SUMS).

## What the proof tools check

| Layer | Result | Scope |
| --- | --- | --- |
| [C syntax](c90/verification/deductive/MATCH.txt) | Compare all 81 definitions across four preprocessor configurations. Project named proof adapters back to original syntax and compare every AST node | Includes the 72 core functions, four checked functions and five tape functions. Assumes the preprocessor, parser and projection semantics |
| [Frama-C WP](c90/verification/deductive/README.md) | 30,009 obligations in 60 records, covering access, arithmetic, frame, call, result and loop checks on four models. Each property has a name and multiplicity | Modular typed contracts. Some functions have only range or footprint postconditions. No full C semantics transfer |
| [Initializer](c90/verification/deductive/context.py) | Eva checks the exact profile prefix, the full initializer and the tape sizes. Separate private-storage checks compare the limbs of the modulus, order, half, one, two and squared radix with the Lean schedules | The public test in the production build excludes the tiny profile. Exact values of the last three arrays need the documented private volatile assumption |
| [Inductive byte loops](c90/verification/byte-loops/README.md) | CBMC loop contracts for wiping and masked updates on arbitrary windows of the specified arrays, covering capacity 66,048 | Two ABIs and the bounded array dimensions. The six separate unsigned-wrap diagnostics are intentional and retained |
| [Sampler](c90/verification/sampler-wp/README.md) | Check the 256-row scan, callback failures, masks, exponents, salt routing, key generation, equality and rejection logic | Helper contracts describe the lower-level computations. Tests of independent providers and live storage remain separate |
| [Fixed provider](c90/verification/tape-init/README.md) | The reader checks byte order and size, position, initialized output and residual length. A separate client checks repeated draws, exact exhaustion and concatenation | Typed caller and copy models, checked-operation summaries and private storage for zero-value postconditions |
| [Connected callback](c90/verification/provider/README.md) | CBMC follows the checked wrappers, real indirect call and both sampler loops. It checks row addresses, widths, consumption, the sender’s first-selection bit and the acceptance decision of each operation | Full-sized disjoint buffers on two ABIs. The observer abstracts helper results and output data |
| [SHAKE and parameter generation](c90/verification/shake-init/README.md) | Check initialized reads in sponge and lane operations, point framing and the full field widths of 65, 98 and 129 bytes | Source-level models and explicit helper contracts. The 192 profile stores a folded public key in 97 bytes but requires 98 bytes for the modulus |
| [Packet functions](c90/verification/codec-init/README.md) | Check the nested accumulator and division loops, mask translation, packing, parsing, encryption and helper initialization | Assumes the listed arithmetic, action and sponge contracts at their call boundaries |
| [Private intermediate values](c90/verification/deductive/README.md#private-action-intermediates) | Eva follows the quotient, slot and 56-round loop. A linked check retains the actual slot and the loop for all three production counts | Summaries check that input numbers are initialized and supply arbitrary initialized outputs within the documented ranges |
| [Private action](c90/verification/action-links/README.md) | Lean tracks all 56 modeled rounds, points, degree order, residuals, success and the conditional byte agreement on nine profile/layout instances. CBMC checks arguments and control in extracted C fragments | The concrete group, twist, chart, orientation, selected-kernel, readiness and source correspondence conditions remain explicit |
| [Recursive collection](c90/verification/validation-init/README.md) | Check initialized prefixes, index bounds, both recursive calls, positive decreasing child counts, the caller’s initial collector call and the permitted writes | Partial correctness under the helper and live-storage contracts. The outer loop needs its separate progress argument |
| [Public validator](c90/verification/zmod/Scan.lean) | The representation proof shows when decoded values are zero, how the successor wraps and why distance decreases. WP checks the loop variant under the corresponding contracts | This is conditional progress. The bound can be enormous. The order criterion has [additional hypotheses](c90/verification/abscissa/README.md) |
| [C observations](c90/verification/source-flow/README.md) | 210 specialized contexts, 5,517 cells and 9,119 rules, including 1,883 observation rules. Lean proves equality for every finite trace prefix of the certified model | The three production translations agree on the graph. The Python translation, alias summaries and choice of observable operations remain trusted |
| [Object observations](c90/verification/tape-trace/README.md) | Both GCC x86-64 configurations have a 53-function graph with both callback edges assigned to the tape reader | Pinned objects, lifting, ABI, memory and call assumptions. Inlined bodies belong to their callers. A separately optimized amalgamation needs a new object proof |
| [Classical experiments](assurance/game-lift/README.md) | 178 EasyCrypt lemmas extend the [42 earlier lemmas](assurance/easycrypt/README.md). Independent octets induce the row laws, bounded selection and the conditional two-stage experiment | The direct H-query probability remains. Transfer to actual hashes, full implementation leakage and quantum oracle semantics remain open |

## Accounting for the C proof records

The [ledger check](assurance/ledger.py) reconciles every row and column total against the per-group inventories on each `sh replay.sh inventory`. The totals count successful obligations, with repeated instances for different configurations, paths and harnesses. They exclude negative controls, supplemental unsigned-wrap diagnostics, Eva properties, dynamic tests and the Lean and EasyCrypt results. The rows overlap in the C functions they check. They cannot be treated as independent security tests or a percentage of the C semantics proved.

| [Record group](evidence/inventory.txt) | Frama-C WP obligations | CBMC runs | CBMC properties |
| --- | ---: | ---: | ---: |
| [Main contracts and supplements](c90/verification/deductive/README.md), including the initialization handoff, copy and scalar comparisons | 30,009 | 19 | 5,406 |
| [Samplers and decisions](c90/verification/sampler-wp/README.md) | 3,276 | 27 | 1,545 |
| [Reader and wrappers](c90/verification/tape-init/README.md), [cursor model](c90/tape/CBMC.txt) and [connected calls](c90/verification/provider/RESULTS.txt) | 1,287 | 22 | 4,150 |
| [SHAKE and parameter generation](c90/verification/shake-init/README.md) | 2,919 | 17 | 2,710 |
| [Packet operations](c90/verification/codec-init/README.md) | 6,388 | 8 | 292 |
| [Collector and validator](c90/verification/validation-init/README.md) | 3,352 | 0 | 0 |
| [Inductive byte loops](c90/verification/byte-loops/RESULTS.txt) | 0 | 10 | 642 |
| [Original bounded checks](c90/verification/bmc/results/) | 0 | 40 | 6,689 |
| [Arithmetic, radix, calls, framing, Keccak, big-endian and other bounded groups](assurance/record_audit.py) | 0 | 710 | 80,642 |
| **Total** | **47,231** | **853** | **102,076** |

The base WP group maps each library function to a checked proof view. The extra groups test particular interfaces more closely. In particular, the handoff checks use the prefix of the actual initializer, the provider checks use the original indirect call, and the negative controls test whether the specified assertions respond to selected changes. Nothing in this total establishes a theorem that every call site satisfies every contract simultaneously.

## How to read the C and Lean connection

1. The [four model records](c90/verification/deductive/results/) name the C functions and the generated proof obligations. The [typed adapters](c90/verification/deductive/add.py) explicitly mark operations such as erasure, context setup and external callbacks that are reasoned about by contract.
2. The [context comparison](c90/verification/deductive/CONTEXT.txt) reads the actual integer literals used in the [Lean profile theorems](c90/verification/limbs/Schedules.lean). It checks every limb, including padding. Symbolic [arithmetic checks](c90/verification/limbs/README.md) handle the recurrence and its bounds.
3. [Montgomery arrays](c90/verification/zmod/README.md) connect digit lists to modular values. The [private schedule](c90/verification/action-links/README.md) and [public group criterion](c90/verification/validation/README.md) use the stated arithmetic and geometry interfaces. The [wire proofs](c90/verification/radix/README.md) address the conversion and comparison steps.
4. The [standalone KEM](assurance/standalone/README.md) establishes the T1–T8 algebra and the conditional success path. The [game record](SECURITY_GAMES.md) distinguishes the law of successful outputs from the mass and visibility of failure.

The gap in this chain is a machine-checked proof relating each actual C execution to these mathematical inputs and transitions. Matching every syntax tree after projection does not prove that the projection preserves all C behaviors. Exact initializer checks and fixed transcripts are useful independent checks of specific correspondences.

## Which guarantees apply at the boundary

* A correct caller supplies valid live capacities, sufficient stack, initialized inputs and the documented disjoint objects. Buffer length is a caller promise. Untrusted length claims cannot make an undersized C object safe.
* A prefilled tape is independent of every other secret, correctly sized, writable and single-use. The caller must supply entropy. The loader clears the declared storage on return. Other copies, crashes, compiler spills and the entropy provider are outside that postcondition.
* The [source](c90/verification/source-flow/README.md) and [object](c90/verification/tape-trace/README.md) observations exclude returned data and statuses as observations of their **values**. The prefilled API makes the provider's control independent of the payload under the reader contract. The original callback API relies on its provider. An application can disclose additional information by branching, retrying or reporting failure kinds.
* A trace proof is specific to the modeled operations. Timing on another CPU, a linked runtime, caches, instruction latency, speculation, power and faults require their own evidence. The research build has no blanket constant-time or memory-safety certification.
* The [message exhaustion bound](SECURITY_GAMES.md#from-independent-bytes-to-a-classical-two-stage-bound) applies before later action and validation gates. The 128, 192 and 256 profile labels have no established security-strength meaning. Formalizing a conditional implication leaves its premises visible. The computational assumption, complete reductions, independent review and deployment qualification remain open.

## Reproduction and history

Follow the [replay guide](REPLAY.md) from an immutable checkout. `sh replay.sh inventory` checks stored evidence, `sh replay.sh fast` builds a small example and `sh replay.sh all` starts the expensive proof and execution groups. No test fixture should supply real keys. [Big-endian emulation](c90/verification/big-endian/README.md) covers byte transcripts and the tiny field. The [full-size execution records](evidence/README.md) state which configurations ran complete exchanges.

The [recovery record](RECOVERY.md) distinguishes reconstructed files from exact historical matches. The two earlier PDFs are versioned snapshots. Use this ledger and the per-directory reports for the subsequent proofs. The [assumption register](ASSUMPTIONS.md) and [five-phase record](CLAIMS.md) are the status references for the manuscript.
