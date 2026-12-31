# Chord KEM v1 verification record

**Research candidate.** The reconstruction reproduces the public v1 examples. The checked statements below have different domains and hypotheses. Their conjunction does not establish a production KEM, a security level or a verified compiler pipeline.

## 1. Algebra and functional correctness

The [Lean Std model](assurance/standalone/Chord.lean) and [Mathlib model](assurance/formal/Chord.lean) use different representations. Both formalize the construction. Each is compiled in an isolated environment.

| Claim | What the checked statement gives | Where its application is conditional |
| --- | --- | --- |
| T1–T3 | The fold respects sign. The midpoint transformation has an inverse before folding. Equality of the ordered folded pair characterizes the specified orbit. | The modulus is odd. The orbit result concerns formal pairs. |
| T4 | The two private evaluations produce the same ordered pair. | The concrete evaluation must realize the composition, commutation and twist rules with the correct sign convention. |
| T5–T6 | Coordinate translation is invertible. Private evaluation recovers the honest message. | Correct action values and lossless codecs are required. |
| T7–T8 | Honest encapsulation agrees with decapsulation and the acceptance rule compares the entire ciphertext. | Total functional model, successful parsing and deterministic hash binding. The bounded code may terminate with an error. |

The [bounded exchange result](c90/verification/exchange/README.md) retains the completion flags explicitly. The [projective and schedule proofs](assurance/formal/README.md) establish conditional progress and relate the remaining exponents to available visits. The [33 recorded executions](c90/verification/visits/README.md) do not quantify over every possible private action or input.

[The private evaluator](c90/verification/action-links/README.md) now has a conditional Lean theorem for the modeled value and status at the end of 56 rounds. A nonzero residual implies failure. The [validator distance proof](c90/verification/zmod/Scan.lean) handles the last wrap to zero as well as ordinary increments. The applied C argument uses explicit zero and increment contracts.

## 2. Security and distribution statements

| Claim | Checked parts | Open parts |
| --- | --- | --- |
| Honest distributions | [Finite sampler laws](assurance/distributions/README.md), pool failure mass, finite oracle tables and the conditional [spread result](assurance/spread-certificate/README.md) | Entropy source, distribution of successful bounded evaluations, interaction with failures, and instantiation of the ideal-class and orientation premises |
| Independent input tapes | [EasyCrypt](assurance/game-lift/README.md) checks slicing, the two bounded pool laws, the conditional selected-row distribution and the classical two-stage bound with a pre-reveal term of $q_D/M$ inside the event bound | Direct H query probability, positive selection, identical independent draws, faithful decoding, setup policy and the concrete oracle interpretation |
| Classical CPA and CCA | [EasyCrypt](assurance/easycrypt/README.md) checks adaptive pre- and post-challenge bounds, explicit rejection, the one-attempt failure policy and conditional comparison of supplied joint laws | The event probabilities, computational prediction assumption, application of the external reduction, concrete implementation law and any additional leakage |
| Quantum random-oracle model | [Lean calculations](SECURITY_GAMES.md#lean-checks-of-the-conditional-bounds) check the numerical substitutions under supplied inequalities | Quantum oracle semantics, external transformation theorem, resource bounds, computational premises and their application to this build |
| SHAKE256 | [Deterministic round and sponge proofs](c90/verification/keccak/README.md), source checks, domain separation and comparisons with independent outputs | An ideal random function is a security-model input. A functional SHAKE proof cannot establish it. |

No independent upper bound on the prediction event is supplied. The profile labels 128, 192 and 256 have no verified bit-strength interpretation. See [the exact games](SECURITY_GAMES.md) for the observation channels, probability formulas and exclusions.

## 3. C90 implementation

| Property | Evidence | Application boundary |
| --- | --- | --- |
| [Modular C contracts](VERIFICATION.md) | Four machine models, runtime assertions, call preconditions, frames, loop checks, initialization supplements and a mapping of the annotated C to the released source | Specified contract strength, projections and model-specific memory conditions |
| [Prefilled buffers](c90/tape/README.md) | Length gates, cursor movement, exact row copies, repeated requests and destination handling on success and failure | Fresh independent secret buffers, nonoverlap, live capacities, the checked-call model and no interference with private storage |
| Field and wire arithmetic | [Primes](assurance/fields/README.md), [limbs](c90/verification/limbs/README.md), [field bridge](c90/verification/zmod/README.md) and [radix loops](c90/verification/radix/README.md) | The correspondence of the operational C reads, writes and representations to the recurrence models |
| Public validator | [Nine array and profile instances](c90/verification/abscissa/README.md) connect coefficient and discriminant guards, the scalar ladder, point tests and short-circuit traversal to the order criterion | Finite curve and twist groups with the stated affine charts and laws, Hasse's bound, reviewed control templates, primitive operations and extraction |
| KEM calls | [Guards](c90/verification/guards/README.md), [dispatch](c90/verification/dispatch/README.md), [framing](c90/verification/framing/README.md), [H dependence](c90/verification/decision/README.md) and [wrapper outputs](c90/checked/README.md) | Live objects, fixed domains, correct helper call effects, entropy and interpretation of failure codes |
| Memory safety | [Eva](c90/verification/composition/README.md), [CBMC](c90/verification/bmc/README.md), modeled [reads](c90/verification/reads/README.md), [writes](c90/verification/ranges/README.md) and [stack use](c90/verification/stack-use/README.md) | Program boundaries, ABI, external stack allowance, byte initialization, caller contracts, lifetimes and faithful translation |
| Secret-dependent observations | A [source dependency theorem](c90/verification/source-flow/README.md), [fixed-provider call graphs](c90/verification/tape-trace/README.md), conditional [optimized trace results](c90/verification/trace/README.md), [wrapper loops](c90/verification/checked-trace/README.md) and [Memcheck executions](c90/verification/ct/README.md) | Both original observations and code generation are target-specific. Hardware timing, speculative and physical behavior and the full linked application remain open. |
| Interoperability | [Public fixtures, independent arithmetic and execution records](evidence/README.md) | Finite results apply to the particular builds, fixtures and test inputs. See the [historical digest comparison](RECOVERY.md). |

The [source map](assurance/c_inputs.py) checks C file assignments and reviewed hashes. The [inventory](evidence/inventory.txt) checks records. The [replay commands](REPLAY.md) actually invoke the respective checkers. A property instance can recur in several harnesses. A Lean dependency report can describe a definition, a helper or a theorem with hypotheses. Neither count measures a percentage of complete verification.

## 4. Contribution and prior art

The [attribution register](PRIOR_ART.md) identifies inherited ingredients and the particular ordered construction proposed in this repository. The [separate screening record](PRIOR_ART.md#separate-screening-record) reports the scope of the repository’s automated literature comparison and focused notes. Worldwide priority, exhaustive coverage of the literature and independent invention are unresolved.

## 5. External validation

The [baseline manuscript](review/Chord-v1-review.pdf), [supplement](review/Chord-v1-supplement.pdf), [assumption register](ASSUMPTIONS.md) and [replay guide](REPLAY.md) are materials for review. Reviewers can start with the following concrete questions.

1. Does the public validator interpretation and the private quotient computation satisfy the action interface on all admitted inputs, including exceptional cases?
2. Which execution law and rejection policy correspond to the security experiment, including exhaustion and failures of required actions?
3. Which compiler and caller assumptions connect the proof objects, initialized bytes, actual memory accesses and observable execution of a linked build?
4. Which hypotheses of the cited transformation and probability bounds are supplied by independent theorems, and which remain assumptions?

No external peer review, deployment audit or certification is recorded. Replaying a project’s own proofs is reproducibility evidence. Independent review requires other reviewers.
