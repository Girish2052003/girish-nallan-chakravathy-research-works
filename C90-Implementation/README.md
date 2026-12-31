# SG-DIFRA Chord KEM v1 in C90

**Experimental research only.** This directory contains a bounded C90 implementation, portable test fixtures and machine-checked parts of the mathematical specification. The 128, 192 and 256 profile labels are research targets. No concrete security level is established.

[Review manuscript (PDF)](review/Chord-v1-review.pdf) · [Build and API](c90/README.md) · [Lean proof map](assurance/standalone/README.md) · [Source provenance](RECOVERY.md) · [Chord specification](../research-isogenies/round18/CHORD.md) · [Conditional reductions](../research-isogenies/round18/CHORD_PROOFS.md)

This is a **reconstruction**. Two C files match previously recorded hashes. The other original implementation files and the full historical verification bundle have not been restored byte for byte. [The provenance record](RECOVERY.md) distinguishes earlier reports from results obtained here.

[Assumption register](ASSUMPTIONS.md) · [Security games and scope](SECURITY_GAMES.md) · [Contribution and prior work](PRIOR_ART.md)

## Reproduce the baseline

Run these commands from `C90-Implementation`. The library itself is C90. The independent oracles require Python 3.10+ and the proof replay requires Lean 4.19.0.

```sh
make -C c90 check
make -C c90 fixtures
make -C c90 full
make -C c90 sanitize
make -C c90 tiny-field
make -C c90 affine
make -C c90 actions
python3 -IBS c90/tests/check_field.py
python3 -IBS c90/tests/check_codec.py
python3 -IBS ../research-isogenies/round18/check_primes.py
sh assurance/standalone/check.sh
sh assurance/fields/check.sh
sh assurance/sampling/check.sh
sh assurance/codec/check.sh
sh c90/verification/lanes/check.sh
sh c90/verification/control/check.sh
sh c90/verification/exchange/check.sh
sh c90/verification/arithmetic/check.sh
sh c90/verification/ct/run.sh
```

`make check` builds the normal library, the test configuration, a 16-bit limb build and the single-file version. It exercises a complete exchange on the small test field and negative checks on the full profiles. `make full` also runs the three full-size known-answer exchanges. The long checks can take many minutes. All embedded test keys and all recorded randomness are public.

| Profile | Public key | Secret key | Ciphertext | Shared key |
| ---: | ---: | ---: | ---: | ---: |
| 128 | 65 B | 38 B | 250 B | 32 B |
| 192 | 97 B | 52 B | 374 B | 32 B |
| 256 | 129 B | 66 B | 498 B | 32 B |

## Evidence and open obligations

[All three full-size C90 known-answer tests](evidence/full-size.txt) matched the published keys and ciphertexts byte for byte. The [evidence index](evidence/README.md) records the inputs, tool versions, scope and commands.

The [field certificate proofs](assurance/fields/README.md) establish primality of the three exact moduli in Lean without taking primality as a hypothesis. [The certificate replay](assurance/fields/CHECKS.txt) checks the general certificate theorem and each witness.

The [six-module Lean replay](assurance/standalone/CHECKS.txt) checks T1–T8, canonical byte encoding, transcript layout, concrete profile sizes and deterministic API agreement and acceptance. The model assumes composition, commutation and sign laws of the action, correct validation of honest coefficients and a deterministic XOF. It does not interpret the C memory model or prove that the physical isogeny implementation realizes those laws.

[Build and small exchange](evidence/c90.txt) · [Arithmetic comparisons](evidence/FIELD.txt) · [Packing and SHAKE](evidence/CODEC.txt) · [Affine comparisons](evidence/AFFINE.txt) · [Exhaustive actions](evidence/ACTIONS.txt) · [Prime certificates](evidence/primes.txt) · [Sanitizers](evidence/sanitizers.txt) · [Memcheck](evidence/memcheck.txt)

The [byte loop proofs](assurance/codec/README.md) relate the model of the C accumulator, quotient loop and salt check to the canonical parser. [SHAKE256 word proofs](c90/verification/lanes/README.md) cover split-word rotation, XOR, χ and lane indexing.

The [bounded control model](c90/verification/control/README.md) checks selection, failure priorities, output clearing and re-encryption comparison under its caller contracts. The [Montgomery model](c90/verification/arithmetic/README.md) proves digit and reduction identities and checks the actual C context constants. The [finite sampling proofs](assurance/sampling/README.md) establish equal counts of eligible first choices for uniform tapes.

The [bounded exchange theorem](c90/verification/exchange/README.md) connects successful message selection and encryption with acceptance when both required receiver computations finish. The [Frama-C Eva analysis](c90/verification/eva/README.md) reported zero alarms across 72 scoped runs.

The [bounded model-checking suite](c90/verification/bmc/README.md) passed 20 CBMC drivers on each of LP64 and ILP32. The [binary review](c90/verification/binary/README.md) records two branch sites per pinned object build requiring additional interpretation. Its Lean lemmas explain those sites under stated assumptions. They do not prove a global constant-time property.

The small-field Memcheck test requires Valgrind with development headers. It marks entropy and the decapsulation secret as undefined during selected calls and makes outputs public only on return. It exercises a successful exchange and a modified ciphertext on both limb configurations. The sanitizer and Memcheck results apply to the executions shown. Universal memory safety, binary constant time and an end-to-end equivalence theorem between the C and Lean programs remain open.

The written single-recipient IND-CPA and IND-CCA bounds use a generated prediction premise and independent ideal hash oracles. They apply to the stated ideal algorithms under their hypotheses. The bounded evaluator can report failure. Its behavior on all tapes, accounting for failure probabilities, the concrete SHAKE256 instantiation, external review, global originality and deployment readiness remain separate obligations.
