# Chord v1 functional verification in Lean 4

This self-contained reconstruction formalizes the functional claims in Round 18 `CHORD_PROOFS.md`. It uses Lean 4.19.0 and its standard library. The source files and the checked declarations in [CHECKS.txt](CHECKS.txt) identify the exact proof statements.

## Reproduce the checks

Install the toolchain in [lean-toolchain](lean-toolchain) and run `sh check.sh` in this directory. The script compiles each local module from source in dependency order, places build products in a fresh temporary directory and treats warnings as errors. It requires no additional Lean packages. The reports from `#print axioms` identify the logical dependencies of each listed theorem. The standard Lean principles that occur are propositional extensionality, quotient soundness and classical choice. The action and validator laws are explicit quantified hypotheses.

## Functional proof map

For every natural number `h`, [Chord.lean](Chord.lean) represents a residue by a number strictly below `p = 2h + 1` and a folded digit by a number strictly below `B = h + 1`. The arithmetic uses bounded representatives. Halving an odd representative first adds the odd modulus. These algebraic identities hold without a primality assumption.

| Claim | Lean declarations in namespace `Chord` | Checked statement |
| --- | --- | --- |
| T1 | `T1_range`, `fold_lift`, `lift_fold`, `T1` | Folding takes the smaller of a representative and its additive inverse. Two labels agree exactly up to sign. |
| T2 | `T2_left`, `T2_right` | Midpoint and half-difference have the two-sided inverse given by sum and difference. |
| T3 | `T3`, `T3_onto` | Folded pairs classify simultaneous negation and interchange, including orbits with fewer than four distinct members. Every label pair occurs over the full residue domain. |
| T4 | `T4_sender`, `T4_receiver`, `T4`, `target_well_defined` | The sender and receiver compute the same target under the action laws. The target depends only on the two folded public values. |
| T5 | `T5` | Translation of two base-`B` digits has subtraction as its inverse in both orders. |
| T6 | `T6_raw`, `T6`, `injection` | Recovery inverts honest emission for any coins. Parsing the honest encoding preserves recovery. Encryption with fixed deterministic coins as a function of the message is injective. |
| T7 | `T7` | Honest decapsulation returns the key derived from the input message. |
| T8 | `T8`, `reject_iff` | An input returns a given key exactly when it is a full re-encryption of a message deriving that key. All inputs outside the encryption image are rejected. |

## Serialization and concrete dimensions

[Wire.lean](Wire.lean) proves both fixed-width unsigned big-endian round trips, bounds and canonical reading. [Bridge.lean](Bridge.lean) packs a salt, sender and two translated digits into `(((salt * B + sender) * B + x) * B + y)`. It proves exact splitting and that every successful parse passes the sender check and reproduces the original bytes. It instantiates T7 and T8 for this codec, conditional on byte capacity and validation of honest senders.

[Transcript.lean](Transcript.lean) checks framing for the v1 domain, two-byte profile label, one-byte tag, public value and message. It proves injectivity for in-range integers with common widths, separation of the G and H tags, exact partition of the retained bits into an exponent tape and salt, and the range from −8 to 7 of each signed nibble.

[Limits.lean](Limits.lean) derives `p = 4 * product(factors) - 1` from explicit lists. Lean's kernel checks the minimal byte widths for each exclusive upper bound. The `tiny`, `v128`, `v192` and `v256` theorems discharge the ciphertext capacity condition in the functional exchange statement. The profile numbers are identifiers.

| Profile | Tape digits | Salt bits | Public bytes | Secret bytes | Message bytes | Ciphertext bytes | G output bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Tiny | 3 | 8 | 1 | 2 | 2 | 4 | 3 |
| 128 | 75 | 438 | 65 | 38 | 130 | 250 | 93 |
| 192 | 104 | 665 | 97 | 52 | 194 | 374 | 136 |
| 256 | 131 | 894 | 129 | 66 | 258 | 498 | 178 |

## Deterministic API

[API.lean](API.lean) connects the byte and transcript definitions. It takes an input tape, maps its signed nibbles in most-significant-first order into action parameters, and encodes the public value and tape. Encapsulation parses public and message bytes. Decapsulation parses the secret tape, recomputes the public value, recovers the message and checks the full ciphertext bytes. G and H use the framed recipient and message. A single abstract deterministic XOF returns a bounded integer for each requested output length.

* `Chord.API.agreement` proves that every nonzero generated recipient and every in-range message yield a ciphertext of the prescribed length and a 32-byte key, with successful decapsulation yielding those key bytes.
* `Chord.API.accepted_exact` proves for arbitrary ciphertext and key bytes that decapsulation returns that key if and only if a message byte string exists for which encapsulation produces that exact pair.
* `bad_pk`, `bad_sk` and `identity_pk` give rejection results for read failures and a zero recipient. `profileTiny`, `profile128`, `profile192` and `profile256` instantiate the API's size obligations.

## Assumptions and limits

* `Action` requires commutativity, reversal of differences, composition on the base orbit and the twist law. A concrete curve implementation must supply these facts. The model uses total functions, so the results apply when all required action computations complete successfully.
* For the concrete exchange theorem the validator must accept each honestly produced folded sender, including zero if it occurs. The API theorem assumes a supplied tape whose public value is nonzero. Random tape generation, retry behavior and certification of field parameters remain separate obligations.
* The same deterministic coin and key derivation functions are used in both directions for a fixed recipient. The statements about framed inputs and tape arithmetic do not verify SHAKE256, its randomness properties or the sampling process.
* This directory models mathematical values and lists of bytes. It does not establish a refinement from C execution, memory safety, constant-time behavior, security reductions, computational hardness or any claimed security level.
