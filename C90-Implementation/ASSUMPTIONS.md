# What the Chord results depend on

This register covers the model and build in this directory. The [mathematical specification](../research-isogenies/round18/CHORD.md), [algebra and reductions](../research-isogenies/round18/CHORD_PROOFS.md) and [round arithmetic](../research-isogenies/round18/ARITHMETIC.md) specify the ideal algorithms. A proof about those algorithms applies to this implementation only after its hypotheses are justified for the code and execution environment.

## Mathematical and protocol obligations

| Obligation | Evidence here | Boundary |
| --- | --- | --- |
| Profile moduli are prime | [Lean order certificates](assurance/fields/README.md) and [independent certificate replay](evidence/primes.txt) | This concerns the three displayed integers |
| Odd-modulus folding, midpoint and orbit classification | [T1–T3](assurance/standalone/Chord.lean) | The orbit theorem quantifies over formal pairs, with no assertion about their generated frequencies |
| Action composition and sign | [The action interface and T4](assurance/standalone/Chord.lean) | The model requires commutation, reversal of a difference, composition at base points and the twist identity. Concrete isogeny arithmetic must instantiate this interface |
| Translation and recovery | T5–T6 | Both sides must use the same recipient convention, independently of the sign chosen by folding |
| Honest acceptance and full re-encryption | [T7–T8](assurance/standalone/Chord.lean), [byte API](assurance/standalone/API.lean) | Honest sender coefficients must pass validation. Encapsulation and decapsulation use identical deterministic G and H. This model assumes total operations |
| Recipient sampling | [Finite sampler](assurance/sampling/README.md) | The mathematical distribution conditions on a nonidentity recipient. The implementation uses two candidate tapes. Entropy errors and required arithmetic failures can interrupt it |
| Message and coin distributions | [Counting](assurance/sampling/Selection.lean), [transcripts](assurance/standalone/Transcript.lean) | Independent uniform bytes and independent ideal hash outputs are external premises. The program uses a callback and SHAKE256 |
| Domain and format | [Profile limits](assurance/standalone/Limits.lean) and [wire model](assurance/standalone/Wire.lean) | Profiles must be agreed externally. Serialization is fixed-width big-endian. Reject noncanonical representatives and preserve the salt in comparison |
| Computational security | [Game statement](SECURITY_GAMES.md) | The prediction bound, ideal-oracle models and external reduction theorems remain premises. No measured or certified bit strength follows |

## Implementation and operational obligations

| Layer | What must hold |
| --- | --- |
| Caller | Disjoint live objects, initialized inputs, valid storage for declared lengths, correct profile, no concurrent mutation and no callback reentry that changes caller objects |
| Entropy | An independent, cryptographically suitable source that fills every byte or signals failure. Correct seeding, process-fork behavior and lifecycle are external |
| Arithmetic | Fixed-width operands and scratch capacities obey the profile bounds. Canonical field values, Montgomery representation, division, word operations and in-place uses must agree with the mathematical recurrences. See the [arithmetic checks](c90/verification/arithmetic/README.md) |
| Projective evaluator | Valid curve and point representations, correct orientation, nondegenerate selected kernel lists, correct image transport and sufficient usable visits per degree. Successful finite traces cannot establish this universally |
| Validator | Sound and complete curve validation for the prescribed domain, including the reference order and twist arguments. The public validator can take variable time. A practical bound for adversarial workloads is outside the functional proof |
| Failure policy | Sampling exhaustion, missing required action steps, invalid local keys, malformed ciphertexts and entropy errors have distinct causes. Retrying, aborting and exposing errors require a protocol-level policy and a matching security game |
| Runtime | The compiler and standard library implement the relevant C semantics. The target has eight-bit bytes and adequate stack space. The [stack-use bounds](c90/verification/stack-use/README.md) require a separate allowance for external calls. Coverage on tested ABIs does not cover every allowed target |
| Leakage | Address traces, branches, instruction latencies, speculative behavior, caches, page activity, error channels and physical leakage require an explicit target and observation model. Masked C source alone gives no such guarantee |
| State | Erase private inputs and temporary data, avoid spills and copies where necessary, protect entropy state, keep secrets out of logs, and handle faults and interruption. The demo and test instrumentation are research tools |
| Verification | Trust the stated Lean kernel and logical principles, correctness of the declarations as specifications, reviewed translation rules, compiler, static-analysis semantics, solvers, witness extraction and test oracles within their documented scope |
| Publication | Independent technical review, systematic novelty assessment, implementation audit and production validation are outstanding. No external endorsement is claimed |

This is a scoped register. It cannot exhaust every future platform, side channel, deployment policy or research hypothesis.

## How the newer results use these premises

| Result | Discharged in this tree | Required to apply it to a deployment |
| --- | --- | --- |
| [Ciphertext spread](assurance/spread-certificate/README.md) | Profile prime lists, tape arithmetic and conditional low-bit injectivity | Concrete ideal class and norm interpretation, splitting and a free oriented action |
| [Distribution laws](assurance/distributions/README.md) | First-eligible laws, abort mass, finite table laws and reduction arithmetic | Correct recipient distribution, independent uniform coins, total ideal action, and a justified bound for every separate failure term |
| [Classical observation games](assurance/easycrypt/README.md) | Exact re-encryption rule, coupled executions, two-stage event bounds, private setup and receiver gates, and conditional transfer | Terminating observers, matching ideal distributions, query-event bounds and a justified observation model. The general transfer also requires two joint distributions with the intended marginals and agreement off the exception events |
| [SHAKE256](c90/verification/keccak/README.md) | Deterministic round and sponge models, C source checks and framing tests | Representation and compiler correspondence. Equality of deterministic outputs supplies no ideal-oracle theorem |
| [Field arrays](c90/verification/limbs/README.md) and [message recovery](c90/verification/zmod/README.md) | Arithmetic equations, loop and alias checks and lossless two-coordinate translation under action agreement | Correct C reads, writes, zero padding and calling conditions. Required actions must succeed and realize the specified oriented coefficients |
| [Radix conversion](c90/verification/radix/README.md) | Byte and limb indexing, capacity bounds, salt masking, parser and packet round trip | Valid profile context, storage and C step correspondence. Eva diagnostics on unsupported library terms are recorded |
| [Order test](c90/verification/validation/README.md) and [affine charts](c90/verification/geometry/README.md) | Curve and twist order sum, ordinary-coordinate coverage, exceptional points, leaf divisibility, early stopping and a conditional acceptance equivalence | Affine chart bijections, group structure, inversion and tangent formulas, Hasse's bound, discriminant and correspondence of the concrete projective computation |
| [Projective and array validator](c90/verification/abscissa/README.md) | Canonical input guard, nonsquare discriminant, ladder and scalar identities, recursive collection and early termination, extended to nine source configurations | Group charts, negation, secant and tangent laws, Hasse, trusted extraction and reviewed control translation, C primitive and storage contracts |
| [Compositional memory checks](c90/verification/composition/README.md) | Runtime checks on caller, ladder, image, slot, schedule and validator bodies. The CBMC index step preserves the live prefix | Disjoint objects, helper effects, smaller recursive calls, library semantics, valid target parameters and coverage of the modeled paths |
| [Core](c90/verification/guards/README.md) and [checked](c90/checked/README.md) interfaces | Modeled guard, byte and status behavior and actual full-size last-candidate fixtures | Especially distinguish a failed core initialization from a failed wrapper call. Use live full-capacity destinations for the wrapper. Wiping the destination does not erase every other copy |
| [Object reads and arguments](c90/verification/reads/README.md) | Read ranges, public metadata, vector-tail conditions and internal pointer parameter cases | Correct symbol and instruction lifting, reachable paths, byte initialization, helper effects, argument delivery and separation of live objects |
| [Instruction traces](c90/verification/trace/README.md) | Kernel checks for modeled observation dependencies and nested calls, plus [wrapper loops](c90/verification/checked-trace/README.md) and [write bounds](c90/verification/ranges/README.md) | Correct extraction, instruction transfer facts, call routing, register conventions, public data, store and address interpretation, supplied memory extents, library behavior, stack discipline, hardware and the observations permitted by the application |

A classical H-query event bound cannot be reused as a quantum query argument. The [game notes](SECURITY_GAMES.md) distinguish the EasyCrypt experiments from the external reduction results. No result here establishes the computational prediction premise. No in-house review can certify independent academic acceptance.

## Assumptions of the C90 verification extension

| Evidence | What a caller or reviewer still has to establish |
| --- | --- |
| [Prefilled entropy](c90/tape/README.md) | The exact number of independent uniform bytes must be generated and checked before the call. Keep both tapes disjoint, secret, writable and single-use. The C library has no internal entropy generator. Clearing a declared buffer does not erase the provider's copies. |
| [Classical two-stage theorem](assurance/game-lift/README.md) | Positive selection probability, the supported-row decoding laws, lossless procedures, the separated setup gate, the fixed observation policy, an independent lazy H and a direct-query bound. The pre-reveal term assumes the observer has the specified public marginal law. |
| [Private action](c90/verification/action-links/README.md) | The concrete evaluator must implement its additive action and twist rules, selected degrees, point selection, image transport, finite chart and kernel conditions. Correct event counting alone cannot guarantee enough ready events in a fixed schedule. |
| [WP inputs](c90/verification/deductive/README.md) | The caller provides valid live inputs and sufficient storage. The typed footprint, initialization, permitted aliasing, library and helper contracts apply at every call. The byte and struct projections must have the intended semantics. The recorded WP memory-model hypotheses remain conditions. |
| [Context values](c90/verification/deductive/CONTEXT.txt) | The calculation uses an eight-bit byte and one of the recorded integer widths. Exact post-doubling constants rely on private volatile scratch behaving like ordinary storage with no external modification. Eva's memory and library models apply. |
| [Source trace](c90/verification/source-flow/README.md) | The C-to-graph translation must account for every consequential operand and alias. Defined execution, equal public input values and addresses, public callback success behavior and the stated observation alphabet are required. |
| [Tape object graphs](c90/verification/tape-trace/README.md) | The compiler, object decoder, ABI, child calls, callback identity, stack and memory facts must match the pinned build. Unmodeled machine effects, different link-time optimization, returned values, faults and caller-visible retries need separate analysis. |
| [Machine and runtime](c90/verification/big-endian/README.md) | Successful cross-builds, emulation and solver runs apply to the stated compilers, integer layouts and fixtures. A new platform requires fresh ABI and compiler validation. |

The [verification ledger](VERIFICATION.md) keeps the separate proof groups and their limits visible. No complete source-to-executable semantics or production assurance case is claimed.
