# Finite distributions and conditional KEM bounds

This package checks finite probability identities and numerical substitutions for SG-DIFRA Chord KEM v1. The source of the modeled equations is [Round 18's Chord proof note](../../../research-isogenies/round18/CHORD_PROOFS.md), together with the [query conventions and source comparison](../../../research-isogenies/round18/SECURITY.md#checking-the-reduction-against-the-source). The profile labels are research identifiers.

**The security conclusions are conditional.** The finite distribution proofs do not establish that the action has the required low-bit distinctness property. The classical and quantum results take the corresponding external HHM inequality and a bound on total one-way success as explicit hypotheses. This package supplies no concrete security level.

## Replay

Run `sh check.sh` here with Lean 4.19.0, Lake and the dependencies pinned by [the formal project](../formal/lake-manifest.json). The script builds the required Mathlib modules, checks the local dependencies, then rebuilds all distribution modules into a fresh temporary directory. The first run may require network access to obtain the pinned packages. The script treats warnings as errors.

[CHECKS.txt](CHECKS.txt) records the checker output, including the logical dependencies of every theorem in this package. The only logical principles reported are Lean's standard propositional extensionality, quotient soundness and classical choice, or no axioms. Mathematical hypotheses appear in theorem types. In particular, an axiom report does not mean that the hypotheses of a conditional theorem have been discharged.

## Probability model

A finite sample space contains equally likely outcomes. For a finite input type Ω and a function f, `points f y` counts the inputs giving y. The quantity `mass f y` divides that count by the size of Ω using exact rational arithmetic. The probability interpretation requires a nonempty sample space. [FiniteLaw.lean](FiniteLaw.lean) proves normalization, ranges, invariance under bijections, independent product laws and a counting criterion for upper bounds. The HHM calculations use real numbers to accommodate square roots.

### Bounded draws

[Rejection.lean](Rejection.lean) uses the [existing first-hit selector](../sampling/Selection.lean). If a single raw draw has U possible values of which G are eligible and R are ineligible, the probability of no eligible value among N independent draws is `(R/U)^N`. Each eligible value has unconditional probability `(1 − (R/U)^N)/G`. Given at least one eligible draw, each has conditional probability `1/G`. Lean checks positivity of the conditioning event for a positive budget and at least one eligible value. The zero-budget case is included in the unconditional formula.

[Tapes.lean](Tapes.lean) proves a bijection between n signed-nibble tapes and the integers below `16^n`. The most significant nibble comes first and each exponent is the nibble minus 8. Splitting each nibble into three upper bits and one low bit produces independent uniform projections. Discarding unused high bits preserves the remaining joint distribution over any fixed batch.

[MessageDraw.lean](MessageDraw.lean), [Parameters.lean](Parameters.lean) and [RawBytes.lean](RawBytes.lean) connect these laws to the byte arrays, masks and budgets in [chord.c](../../c90/chord.c). The count M is the message-space size `B²` for radix `B = (p+1)/2`. Retaining e random bits gives L = `2^e` potential candidates. The checker verifies `M ≤ L ≤ 2M`. With 256 uniform draws the exact message retry probability is `((L−M)/L)^256`, at most `2^(-256)`. The first accepted message is uniform on the full two-digit space.

| Profile | Tape digits n | Salt bits s | Secret high bits discarded | G high bits discarded | Message mask | Message bits e |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 128 | 75 | 438 | 4 | 6 | 31 | 1037 |
| 192 | 104 | 665 | 0 | 7 | 127 | 1551 |
| 256 | 131 | 894 | 4 | 6 | 1 | 2057 |

For key generation let z be the probability that a single independent tape gives folded recipient zero. The two-draw retry probability is exactly `z²`. Given success, the selected tape is uniform over the eligible tapes. This statement concerns tapes. It does not imply uniformity over public coefficients or ideal classes.

The modeled source supplies independent uniform bytes and every required arithmetic operation completes. Callback failures, interrupted sampling, exhausted action schedules and input-dependent arithmetic failures require their own analysis. The abstract transform uses a uniform message, as obtained by the modeled bounded sampler conditional on success. Its game does not count API retries as ordinary encapsulations.

## Randomized encryption and spread

[Uniformity.lean](Uniformity.lean) verifies that translation by any fixed mask is a permutation of the message space. For any offset and side information computed from a finite input, an independent uniform message gives a uniform translated body jointly with that side information. Specializations cover the public header and the full underlying input. The module proves correct randomized byte decryption for every message and coin string. Under an honest recipient, equal randomized ciphertexts require identical messages, salts and folded sender values.

[Spread.lean](Spread.lean) uses the following precise hypothesis, named `LowDistinct`. For each fixed assignment of all upper three nibble bits, distinct vectors of low bits produce distinct **oriented** action coefficients before folding. This is a property of the supplied action and tape interpretation.

* Zero has at most one preimage per upper-bit assignment, so `z ≤ 1/2^n`. Under this hypothesis the two-draw key retry probability is at most `(1/2^n)^2`.
* Each folded sender has at most two oriented representatives. The proof injects a fixed folded fiber into the upper-bit assignments paired with a Boolean. Each folded sender thus has at most `2·8^n` preimages.
* Ciphertext bytes fix the salt and folded sender. For every fixed public value, fixed message and arbitrary byte string, at most `2·8^n` of the `16^n·2^s` coin strings give that ciphertext. Its probability is bounded by `1/2^γ` when `n+s = γ+1`.

This spread bound concerns the randomized encryption coins or a fresh ideal G table at a fixed message. It does not assert randomness of a fixed derandomized encryption given its complete G table.

## Ideal functions and explicit rejection

[IdealTable.lean](IdealTable.lean) proves finite function-table laws for one address, distinct addresses and disjoint subsets, and invariance under independent output trimming. [TaggedStreams.lean](TaggedStreams.lean) assigns each tagged message input an independent ideal stream of the longer byte width. Its addresses inject into the profile-specific and recipient-bound byte frames. G consumes all the bytes and discards the unused high bits. H uses the first 32 bytes. A bijection separates the resulting two entire functions and their unused output bits. Consequently the **full table pair** has the independent uniform law.

[FOPremises.lean](FOPremises.lean) proves canonical input separation, honest recovery, exact acceptance and rejection, and message injectivity for every fixed G. The failing-plaintext event has mass zero even for an arbitrary finite selection of correlated G tables and messages. The H output is independent of the G-derived ciphertext for each fixed input message. [VerifiedInputs.lean](VerifiedInputs.lean) collects the scheme-specific premises, including the cardinals, sampling laws, spread and failure bounds used in the numerical theorems.

[KeyCoupling.lean](KeyCoupling.lean) covers a finite classical experiment with no direct H queries. Replace H at the challenge message by an independent challenge key and exchange the old value into the extra random slot. This involution preserves the uniform law. Every permitted decapsulation reply stays fixed because the challenge ciphertext is excluded and acceptance requires exact re-encryption. Any Boolean observer of the resulting view has zero absolute guessing bias. It may inspect the entire function of permitted classical replies. The theorem does not formalize quantum states or quantum query access.

## From the byte batches to the joint experiment

[Conditioning.lean](Conditioning.lean) and [Experiment.lean](Experiment.lean) combine the independent key and message byte batches with the independent tagged stream table. The ideal successful sample contains the eligible secret tape, the two-digit message and both entire ideal functions. The key type includes a proof of eligibility. The extra eligibility check used to construct this subtype is proved redundant.

Let `z` be the zero-recipient frequency above, `r = ((L−M)/L)^256` and `p = (1−z²)(1−r)`. Under `LowDistinct`, p is positive. For **every** deterministic view of the full ideal sample and any output y, the probability of successful bounded sampling with view y equals p times the probability of y under the independent uniform ideal sample. Dividing by p gives equality of the two laws conditional on success. A view can compute a complete exchange from the secret, message and tables or retain all of those values.

Before conditioning, the bounded sampler has an explicit abort outcome. Against the successful ideal sample, its total variation distance is exactly

```
1 − p = 1 − (1−z²)(1−r) ≤ (1/2^n)^2 + (1/2)^256.
```

The proof bounds every Boolean event and exhibits an event attaining the bound, namely observation of abort. Any deterministic output processing can only reduce the discrepancy. These are probability differences for the sampling experiment and are kept separate from the conditional security inequalities below.

The theorems `with_exceptions` and `action_coins` allow an additional exceptional event on the same input space, with optional independent randomness for the action evaluator. They require the actual observation and the bounded observation to agree on every input outside the event. In that case the upper bound gains a separate additive `Pr[bad]`. The event may depend on all sampled inputs. Neither its probability nor agreement for the compiled program is proved here. Modeling biased sources or callback failures would also require a justified coupling.

## Matching the initialization of the classical games

[Initialization.lean](Initialization.lean) checks a finite version of [EasyCrypt's `Sample.start`](../easycrypt/Chord.ec) under the product interpretation of its four distributions. The world comprises the eligible secret tape and G table, the challenge message is uniform, and the remaining inputs are a uniform H table and two independent keys. The observer sees the effective H table, the displayed key and the side information. It cannot inspect the discarded entry or unused key.

In the real-key case the program replaces H at the challenge message by the displayed key. In the independent-key case it replaces H there by the fresh key. For either challenge bit a permutation converts these draws into the ordinary ideal table and key experiment with an unused extra key. The equality holds for all deterministic observations of the stated view. This is a mathematical correspondence between the two models. No cross-language checker connects Lean and EasyCrypt.

The theorem `conditional_start` links the initialization law to the bounded byte batches, tagged streams and one independent 32-byte block, conditional on successful sampling. The theorem `test_distance` gives the unconditional event bound `1 − p` including an explicit abort. If abort always produces the same fixed Boolean decision for both bits, and no earlier output is observed on abort, `common_abort` gives the sharp equality

```
bounded absolute guessing bias = p × ideal absolute guessing bias.
```

This last equality assumes only sampler exhaustion can abort the experiment. It does not cover observable callback behavior, timing, action failures, invalid inputs or an observer who already saw a partial transcript before the abort. The observation can be any deterministic function of the view. Restrictions on direct oracle access and adaptive queries are imposed separately in the [EasyCrypt games](../easycrypt/README.md).

## What the HHM instantiation establishes

[HHMClassical.lean](HHMClassical.lean), [HHMQuantum.lean](HHMQuantum.lean) and [ProfileBounds.lean](ProfileBounds.lean) check the numerical part of the one-way branches of [Hövelmanns, Hülsing and Majenz, Corollary 2, p. 14](https://arxiv.org/pdf/2203.10182v1#page=14) and [Corollary 8, pp. 37–38](https://arxiv.org/pdf/2203.10182v1#page=37). The external hypotheses `ClassicalCitation` and `QuantumCitation` state the respective inequalities with variable spread and failure allowances. The user of those results must establish their applicability to the particular game, winning probability and one-way success value. The imported source reductions themselves have not been formalized in this package.

The winning probability is measured by absolute bias `|Pr[win] − 1/2|`. For positive qH the proofs substitute zero failure and spread at most `2^(-4t)`. The parameter η bounds the total randomized one-way success at the applicable classical or quantum resource budget. The following are the resulting bounds.

| Model | Upper bound on absolute guessing bias |
| --- | --- |
| Classical, CCA | `(qG+qH+qD+1)·η + 2·qD / 2^(4t)` |
| Classical, CPA | `(qG+qH+1)·η` |
| Quantum hashes, classical decapsulation, CCA | `8·(depth+qD)·√(width·η) + 24·qD·(qG+4·qD) / 2^(2t)` |
| Quantum hashes, CPA | `8·depth·√(width·η)` |

The proof checks monotonicity in the numerical error allowances and query resources, the square-root exponent, the `qD = 0` specialization, and the optional cap at 1/2 for a valid winning probability. If the **additional external premise** `ow ≤ 4·ε` is supplied, the factor four appears inside the quantum square root. No value or upper bound for ow or ε is established here.

| Profile | Spread exponent γ | Square-root exponent | Forward quotient slots under the specified schedule |
| --- | ---: | ---: | ---: |
| 128 | 512 | 256 | 1800 |
| 192 | 768 | 384 | 2496 |
| 256 | 1024 | 512 | 3144 |

The resource expressions separate `qG+qH+qD` simulation calls from `depth+qD` rounds. The slot calculation counts three forward actions with 8n slots each. These counts omit reversible evaluation, uncomputation, memory, advice and simulation costs. Those costs must be included when instantiating a one-way success premise.

## Scope of the claims

The abstract action laws and honest sender validation are hypotheses inherited from the [Mathlib model](../formal/Chord.lean). Instantiating them for all concrete C executions and establishing low-bit distinctness are separate obligations. The tables in this package are ideal finite functions for a single profile and recipient. The package makes no claim of concrete SHAKE256 security, security for multiple recipients, coherent decapsulation, constant-time execution, memory safety, or independent academic validation.
