# Chord explicit rejection in EasyCrypt

[Checked program and proofs](Chord.ec) · [Replay record](CHECKS.txt) · [Game conventions](../../SECURITY_GAMES.md)

The experiment has one recipient. A classical observer sees the public key, challenge ciphertext and proposed shared key before making adaptive queries. The ideal transform in this model re-encrypts the complete ciphertext. All compared values have mathematical equality, including ciphertexts representing malformed strings. The observer never sees the internal state of `Table`. It may keep its own state across oracle calls.

## Statements

Let `p` and `q` be the probabilities of answering “real” with a real and an independent challenge key respectively. For total executions with a fair choice of challenge bit the guessing bias is \(|(p+1-q)/2-1/2|\).

| Checked declarations | Scope |
| --- | --- |
| `checked_image`, `exact_acceptance` | Acceptance implies the complete ciphertext equals deterministic re-encryption. The converse requires correct recovery of every honest deterministic encryption. |
| `excluded`, `off_point` | Changing the H value at the challenge message cannot alter an allowed decapsulation reply. This implication uses the equality test alone. |
| `coupled_start`, `no_H`, `no_H_bias` | Matching draws leave the public challenge identical. The two output probabilities coincide for an observer with G and decapsulation access only. |
| `adaptive_coupling`, `adaptive_distance`, `bias_distance`, `adaptive_bias` | With direct H access the absolute gap in the output probabilities is at most the probability of a direct challenge-message H query in the independent-key game. The fair guessing bias is at most half that probability. The observer must terminate under lossless oracle calls. |
| `exception_distance`, `bounded_transfer` | For two supplied joint laws, require that the bounded and ideal output bits coincide outside their respective exceptional events. Then the increase in bias is at most half the sum of those event probabilities. |
| `conditional_cca`, `conditional_no_H` | These combine the transfer rule and the two ideal game results under explicit marginal and alignment requirements. |

A CPA observer that makes no decapsulation calls is included. The quantitative result permits adaptive queries and repeated oracle calls. No argument assumes that different messages have distinct H outputs.

## Adaptive access before the challenge

[TwoStage.ec](TwoStage.ec) adds a separate experiment. It draws the challenge privately at setup and gives the observer the public key. The first call to `challenge` reveals the ciphertext and displayed key. Another call returns exactly the same pair. The observer may also stop without asking. Both stages allow direct G and H queries.

In CPA mode the decapsulation oracle always returns rejection. In CCA mode decapsulation before the reveal answers all valid requests, including a request that happens to match the future challenge. Once the challenge is revealed the matching ciphertext is excluded. The variables `direct` and `early` respectively record a direct H query at the challenge message and a pre-reveal decapsulation query at the challenge ciphertext. Neither flag is observable through the oracle interface.

Theorems `online_coupling` and `online_distance` couple executions up to the union of those events. The invariant `classify` and lemmas `hit_split` and `early_cpa` separate their contributions. With probabilities taken in the independent-key experiment, `online_bias` bounds fair guessing bias by half the sum of the two event probabilities. In `online_cpa` the early term is zero. The statement `online_bounded` adds half the sum of the two exceptional probabilities under the same marginal and alignment requirements as the first game. These lemmas allow the direct query in either stage and count an early ciphertext match even when recovery fails. The terms may overlap and are only upper bounds.

## One attempt with local failures

[Failure.ec](Failure.ec) constructs a third classical experiment. A pair `(s,x)` comes from a joint distribution `ds`. The world `s` can contain the recipient, a G table, private tapes and any other state used by the setup and receiver predicates. No independence between `s` and the message `x` is required for the inequality. The new game draws the independent H table and two keys only after a successful private setup.

1. If `ready s x` fails the experiment answers false without starting the observer. The bit value cannot affect this gate.
2. On success the observer gets the public key. It may use all four procedures as in the two-stage experiment. The receiver can reject on any `receive_ok s c` failure, including a bounded arithmetic failure. A successful response requires a recovered message and a complete ciphertext match. The check is independent of H. The API reveals one rejection outcome.
3. An early request contributes to `Gate.early` only in CCA mode before the reveal and only if the checked result is the challenge message. By `response_match` this implies the earlier ciphertext event. The indicator can stay false even on a matching ciphertext when the receiver rejects.

For either CPA or CCA, `attempt_joint` bounds the fair guessing bias by half the probability of the **union** of this event with a direct H query at the challenge message in the independent-key run. That probability is at most the setup success probability. The latter is exactly `mu ds passed` by `attempt_setup` for lossless table, key and observer procedures. The lemma `attempt_bias` also gives the sum bound, and `attempt_cpa` removes the early term entirely. The theorem quantifies over the input law. For positive success mass `setup_law` justifies using `dcond ds passed` for a separate experiment on successful draws.

These statements need no alignment of two arbitrary output couplings. They concern a specific failure policy. A concrete instantiation requires a joint draw of the right law, bit-independent setup before the observer starts, independent H values, deterministic G and re-encryption with the same recipient binding, a receiver whose decision is independent of H and a channel that exposes only rejection or a key. The equality checks do not prove any bound on the frequency of H queries at the challenge message. They also leave retries, early interaction on failed setup, separate diagnostic codes and timing observations outside this model.

## Interpretation and outstanding work

`world` contains the fixed recipient state and the G table. `tape` reads G. `code` calls `enc` with those same coins. `recover` returns an optional message. `checked` re-encrypts a recovered candidate and compares the full result. `answer` returns rejection for the challenge itself or any failed check.

The first two games use independent draws from four abstract distributions. For the intended random-oracle interpretation, instantiate `di` with the generated recipient and independent G, `dm` with the uniform folded message pair, `dh` with a table of independent uniform keys and `dk` with a uniform 32-byte key. One entry of the H table is replaced with the displayed key in the real game and a separate fresh key in the independent game. This is the ordinary product law when the entries are independent uniform keys. The proof compares these two explicitly defined programs. No EasyCrypt axiom identifies arbitrary tables with SHAKE256. Losslessness of the samplers and observer is needed for the fair guessing interpretation.

The remaining event probability in `adaptive_bias` has no numerical bound here. The proofs use classical procedure calls. They do not model quantum queries, implement the external FO reduction, establish the prediction premise, or count resources in a quantum simulator.

The transfer statement is an inequality on joint distributions. A C-level application needs an actual coupling for each bit value. A reviewer must establish the bounded marginal, the ideal marginal, agreement of observations off the exceptional event and an upper bound on its probability. Relevant events include sampler exhaustion, callback failure and action or validation failure. Resampling or exposing failure information can change the experiment. No assumption that these effects are small is built into the theorem.

## Replay

The recorded run used [EasyCrypt r2026.10](https://github.com/EasyCrypt/easycrypt/tree/859766e50e936fb9e420fb6fb1ad8824ffb8d83e) built with OCaml 5.4.0, Dune 3.24.2 and the release build environment, with Z3 4.12.6 registered through Why3. Configure that Z3 version in Why3, then run

```sh
sh check.sh
```

`EASYCRYPT` can name the executable. The script runs `compile -no-eco` on all three local proof files, checks for a successful end of input and rejects diagnostic errors. It then deliberately submits a separate invalid lemma to make sure proof checking is active. The proof files have no local axioms or admitted goals. The trusted base includes EasyCrypt, its imported theories and mathematical primitives, Why3, the SMT solver and the chosen interpretation of the abstract types and operations. No Lean kernel rechecks these SMT results.
