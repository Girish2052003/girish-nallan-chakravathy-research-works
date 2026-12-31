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
| Runtime | The compiler and standard library implement the relevant C semantics. The target has eight-bit bytes and adequate stack space. Coverage on tested ABIs does not cover every allowed target |
| Leakage | Address traces, branches, instruction latencies, speculative behavior, caches, page activity, error channels and physical leakage require an explicit target and observation model. Masked C source alone gives no such guarantee |
| State | Erase private inputs and temporary data, avoid spills and copies where necessary, protect entropy state, keep secrets out of logs, and handle faults and interruption. The demo and test instrumentation are research tools |
| Verification | Trust the stated Lean kernel and logical principles, correctness of the declarations as specifications, reviewed translation rules, compiler, static-analysis semantics, solvers, witness extraction and test oracles within their documented scope |
| Publication | Independent technical review, systematic novelty assessment, implementation audit and production validation are outstanding. No external endorsement is claimed |

This is a scoped register. It cannot exhaust every future platform, side channel, deployment policy or research hypothesis.
