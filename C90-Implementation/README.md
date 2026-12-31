# SG-DIFRA Chord KEM v1 in C90

**Experimental research only.** This directory contains a bounded C90 implementation, portable test fixtures and machine-checked parts of the mathematical specification. The 128, 192 and 256 profile labels are research targets. No concrete security level is established.

[Reproduction guide](REPLAY.md) · [Review manuscript (PDF)](review/Chord-v1-review.pdf) · [Build and API](c90/README.md) · [Lean proof map](assurance/standalone/README.md) · [Source provenance](RECOVERY.md) · [Chord specification](../research-isogenies/round18/CHORD.md) · [Conditional reductions](../research-isogenies/round18/CHORD_PROOFS.md)

This is a **reconstruction**. Two C files match previously recorded hashes. The other original implementation files and the full historical verification bundle have not been restored byte for byte. [The provenance record](RECOVERY.md) distinguishes earlier reports from results obtained here.

[Assumption register](ASSUMPTIONS.md) · [Security games and scope](SECURITY_GAMES.md) · [Contribution and prior work](PRIOR_ART.md)

## Checks by layer

| Layer | Result in this reconstruction | Remaining boundary |
| --- | --- | --- |
| [Field certificates](assurance/fields/README.md) | All three moduli proved prime | No security estimate follows |
| [Functional specification](assurance/standalone/README.md) | Lean T1–T8 and byte API | Action and validator contracts |
| [Arithmetic and control](c90/verification/exchange/README.md) | Montgomery recurrence, byte loops, mask operations, finite sampling and conditional exchange | Translation of C to the value models |
| [Projective action](assurance/formal/README.md) | Conditional ladder, transport and schedule proofs with [33 observed action records](c90/verification/visits/README.md) | Geometric hypotheses and sufficiency of the finite schedule on arbitrary inputs |
| [Executed checks](evidence/README.md) | Full-size KATs, exhaustive small-field checks, 11 reference tests, memory and arithmetic checks | Scope of tested inputs and modeled objects |
| [Implementation review](c90/verification/binary/README.md) | Pinned compiler and branch checks | Global machine-level constant time and memory safety |
| [Confidentiality](SECURITY_GAMES.md) | [EasyCrypt classical game and exception bounds](assurance/easycrypt/README.md) | Computational premise, reduction mechanization and transfer to the bounded implementation |

## Reproduce the baseline

Run these commands from `C90-Implementation`. For the complete set of commands including projective proofs, tools and trace replay, use [the replay guide](REPLAY.md). The library itself is C90. The independent oracles require Python 3.10+ and the proof replay requires Lean 4.19.0.

```sh
make -C c90 check
sh c90/checked/run.sh light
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
sh c90/verification/keccak/check.sh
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

The [proof inventory](evidence/inventory.txt) indexes the Lean sources, including the 33 fixed execution witnesses. It records declared dependencies and additional helper checks. The [provenance table](RECOVERY.md#comparison-with-the-new-runs) compares the new runs with the earlier results.

[All three full-size C90 known-answer tests](evidence/full-size.txt) matched the published keys and ciphertexts byte for byte. The [evidence index](evidence/README.md) records the inputs, tool versions, scope and commands.

The [field certificate proofs](assurance/fields/README.md) establish primality of the three exact moduli in Lean without taking primality as a hypothesis. [The certificate replay](assurance/fields/CHECKS.txt) checks the general certificate theorem and each witness.

The [six-module Lean replay](assurance/standalone/CHECKS.txt) checks T1–T8, canonical byte encoding, transcript layout, concrete profile sizes and deterministic API agreement and acceptance. The model assumes composition, commutation and sign laws of the action, correct validation of honest coefficients and a deterministic XOF. It does not interpret the C memory model or prove that the physical isogeny implementation realizes those laws.

[Build and small exchange](evidence/c90.txt) · [Arithmetic comparisons](evidence/FIELD.txt) · [Packing and SHAKE](evidence/CODEC.txt) · [Affine comparisons](evidence/AFFINE.txt) · [Exhaustive actions](evidence/ACTIONS.txt) · [Prime certificates](evidence/primes.txt) · [Sanitizers](evidence/sanitizers.txt) · [Memcheck](evidence/memcheck.txt)

The [byte loop proofs](assurance/codec/README.md) relate the model of the C accumulator, quotient loop and salt check to the canonical parser. [The SHAKE256 proofs](c90/verification/keccak/README.md) connect split words, all 24 Keccak rounds, the sponge and the deterministic byte API. CBMC separately checks C round equations and message framing for the KEM widths.

The [bounded control model](c90/verification/control/README.md) checks selection, failure priorities, output clearing and re-encryption comparison under its caller contracts. The [Montgomery model](c90/verification/arithmetic/README.md) proves digit and reduction identities and checks the actual C context constants. The [finite sampling proofs](assurance/sampling/README.md) establish equal counts of eligible first choices for uniform tapes. [The distribution package](assurance/distributions/README.md) checks the exact sampler-only discrepancy, finite ideal tables, conditional spread and the arithmetic of both HHM bounds.

The [bounded exchange theorem](c90/verification/exchange/README.md) connects successful message selection and encryption with acceptance when both required receiver computations finish. The [Frama-C Eva analysis](c90/verification/eva/README.md) reported zero alarms across 72 scoped runs.

The [bounded model-checking suite](c90/verification/bmc/README.md) passed 20 CBMC drivers on each of LP64 and ILP32. The [binary review](c90/verification/binary/README.md) records two branch sites per pinned object build requiring additional interpretation. Its Lean lemmas explain those sites under stated assumptions. They do not prove a global constant-time property.

The small-field Memcheck test requires Valgrind with development headers. It marks entropy and the decapsulation secret as undefined during selected calls and makes outputs public only on return. It exercises a successful exchange and a modified ciphertext on both limb configurations. The sanitizer and Memcheck results apply to the executions shown. Universal memory safety, binary constant time and an end-to-end equivalence theorem between the C and Lean programs remain open.

The written single-recipient IND-CPA and IND-CCA bounds use a generated prediction premise and independent ideal hash oracles. They apply to the stated ideal algorithms under their hypotheses. The bounded evaluator can report failure. Its behavior on all tapes, accounting for failure probabilities, the concrete SHAKE256 instantiation, external review, global originality and deployment readiness remain separate obligations.
