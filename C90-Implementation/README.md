# SG-DIFRA Chord KEM v1 in C90

**Experimental research only.** This directory contains a bounded C90 implementation, portable test fixtures and machine-checked parts of the mathematical specification. The 128, 192 and 256 profile labels are research targets. No concrete security level is established.

[C90 proof coverage](VERIFICATION.md) · [Five-phase verification record](CLAIMS.md) · [Reproduction guide](REPLAY.md) · [Baseline manuscript (PDF)](review/Chord-v1-review.pdf) · [Verification supplement (PDF)](review/Chord-v1-supplement.pdf) · [Build and API](c90/README.md) · [Lean proof map](assurance/standalone/README.md) · [Source provenance](RECOVERY.md) · [Chord specification](../research-isogenies/round18/CHORD.md) · [Conditional reductions](../research-isogenies/round18/CHORD_PROOFS.md)

This is a **reconstruction**. Two C files match previously recorded hashes. The other original implementation files and the full historical verification bundle have not been restored byte for byte. [The provenance record](RECOVERY.md) distinguishes earlier reports from results obtained here.

[Assumption register](ASSUMPTIONS.md) · [Security games and scope](SECURITY_GAMES.md) · [Contribution and prior work](PRIOR_ART.md)

The new [single-use entropy interface](c90/tape/README.md) accepts exactly two key-generation draws or 256 message draws in one mutable buffer. The original C90 APIs and wire format are unchanged. The [proof coverage ledger](VERIFICATION.md) connects the C source, the proof inputs, their machine models and the remaining conditions. Start with the [replay guide](REPLAY.md) to reproduce an individual result.

## Checks by layer

| Layer | Result in this reconstruction | Remaining boundary |
| --- | --- | --- |
| [C contracts](c90/verification/deductive/README.md) | [Six WP groups](VERIFICATION.md#accounting-for-the-c-proof-records) check 47,231 obligations. The main group covers all 81 definitions across four machine configurations. Eva checks the initializer and exact buffer widths | Selected preconditions and postconditions, typed projections, live storage, separation, initialized reads and arithmetic models |
| [Entropy and outputs](c90/verification/tape-init/README.md) | Typed cursor, [connected callbacks](c90/verification/provider/README.md), draw sequence, length checks and clearing. [Sampler proofs](c90/verification/sampler-wp/README.md) cover first selection, callback failure and receiver decisions | Byte provider, disjointness, helper call effects and volatile semantics |
| [Private action](c90/verification/action-links/README.md) | Conditional arithmetic result through all 56 rounds, a success criterion and the modeled byte exchange | Group and kernel laws, event readiness, matching representation, helper semantics and source translation |
| [Source trace](c90/verification/source-flow/README.md) and [callback graphs](c90/verification/tape-trace/README.md) | Lean relational proof over 9,119 extracted source rules and two 53-function object graphs | Extraction, actual memory and call behavior, observables, compiler and platform |
| [Field certificates](assurance/fields/README.md) | All three moduli proved prime | No security estimate follows |
| [Functional specification](assurance/standalone/README.md) | Lean T1–T8 and byte API | Action and validator contracts |
| [Limb equations](c90/verification/limbs/README.md) and [field bridge](c90/verification/zmod/README.md) | CIOS multiplication, exponentiation, inversion, character, digit-array message restoration and 391 CBMC runs | Array correspondence, C semantics, action agreement and helper contracts |
| [Radix conversion](c90/verification/radix/README.md) | Message and ciphertext capacities, indexed quotient and remainder, salt scan, packet round trip, 85 CBMC runs and eight i386 Eva checks | Source mapping, call preconditions and library models |
| [Public order test](c90/verification/validation/README.md) | Conditional acceptance equivalence from [Montgomery arrays and the projective ladder](c90/verification/abscissa/README.md) through [curve and twist geometry](c90/verification/geometry/README.md), for all nine profile/layout cases | Group charts and laws, affine tangent and secant rules, Hasse, source mapping and C semantics |
| [Arithmetic and control](c90/verification/exchange/README.md) | Montgomery recurrence, byte loops, mask operations, finite sampling and conditional exchange | Translation of C to the value models |
| [Projective action](assurance/formal/README.md) | Conditional ladder, transport and schedule proofs with [33 observed action records](c90/verification/visits/README.md) | Geometric hypotheses and sufficiency of the finite schedule on arbitrary inputs |
| [Executed checks](evidence/README.md) | Full-size KATs, exhaustive small-field checks, 11 reference tests, memory and arithmetic checks | Scope of tested inputs and modeled objects |
| [Argument guards](c90/verification/guards/README.md) and [dispatch](c90/verification/dispatch/README.md) | Failure precedence, clearing and every API output position under helper contracts | Valid storage, successful context setup and correct helper effects |
| [Checked C90 interface](c90/checked/README.md) | Complete destination masking, Boolean result, last-candidate fixtures and [optimized wrapper proofs](c90/verification/checked-trace/README.md) | Caller storage, core operation and machine model |
| [Optimized objects](c90/verification/trace/README.md) | Conditional equality of branch and address observations across 90 function/build pairs | Instruction and register interpretation, ABI, memory ranges, callbacks and hardware |
| [Stack use](c90/verification/stack-use/README.md) | Twelve entry bounds on two optimized builds, including recursion and the red zone | Valid ABI interpretation, collector split chains and an additional allowance for external calls |
| [Read ranges](c90/verification/reads/README.md) | 2,795 load sites classified, including 22 vector tails excluded by profile lengths. [Argument checks](c90/verification/reads/arguments/README.md) cover 592 internal calls and tail transfers | Address and frame interpretation, initialized subobjects, correct delivered arguments, external calls and ABI |
| [Write ranges](c90/verification/ranges/README.md) | 232 of 232 previously listed write sites and six initialization records under the object contracts | Correct extraction and interpretation, input ranges, ABI, memory separation, library and helper effects |
| [Dependence on H](c90/verification/decision/README.md) | Lean factors the reply through accepted messages. Paired C runs check gates and ciphertext equality for arbitrary H outputs | The other tapes, call results and memory contracts remain fixed |
| [Confidentiality](SECURITY_GAMES.md) | [Classical games](assurance/easycrypt/README.md) and [conditional tape and query bounds](assurance/game-lift/README.md) | Computational premise, reduction mechanization and transfer to the bounded implementation |

## Full-size execution results

GCC and Clang accepted the core, checked and tape distributions under strict C90 diagnostics. The [i386 emulation](evidence/i386-full.txt), [native 16-bit-limb](evidence/small-full.txt) and [host ASan/UBSan](evidence/asan-full.txt) drivers produced identical result logs. The [Clang single-file checked build](evidence/clang-checked.txt) matched the [GCC multi-file checked build](c90/checked/FULL.txt) through the last recipient and message draws. [Memcheck](c90/verification/ct/README.md) reported no error on the small and three full-size marked-input exchanges. These runs exercise the public fixtures.

The [big-endian replay](c90/verification/big-endian/README.md) checks byte transcripts, exhaustive tiny-field calculations and light suites on emulated s390x and native x86-64. The transcripts include production sizes. Full-size private actions are outside that emulation result.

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

`make check` builds both static libraries, the test configuration, a 16-bit limb build and both single-file versions. [The checked C90 file](c90/single/chord_checked.c) includes all five core units and the checked interface. It exercises a complete exchange on the small test field and negative checks on the full profiles. `make full` also runs the three full-size known-answer exchanges. The long checks can take many minutes. All embedded test keys and all recorded randomness are public.

| Profile | Public key | Secret key | Ciphertext | Shared key |
| ---: | ---: | ---: | ---: | ---: |
| 128 | 65 B | 38 B | 250 B | 32 B |
| 192 | 97 B | 52 B | 374 B | 32 B |
| 256 | 129 B | 66 B | 498 B | 32 B |

## Evidence and open obligations

The [replay inventory](evidence/inventory.txt) indexes the Lean sources, including the 33 fixed execution witnesses. It records declared dependencies and additional helper checks. The [provenance table](RECOVERY.md#comparison-with-the-new-runs) compares the new runs with the earlier results.

[All three full-size C90 known-answer tests](evidence/full-size.txt) matched the published keys and ciphertexts byte for byte. The [evidence index](evidence/README.md) records the inputs, tool versions, scope and commands.

The [field certificate proofs](assurance/fields/README.md) establish primality of the three exact moduli in Lean without taking primality as a hypothesis. [The certificate replay](assurance/fields/CHECKS.txt) checks the general certificate theorem and each witness.

The [six-module Lean replay](assurance/standalone/CHECKS.txt) checks T1–T8, canonical byte encoding, transcript layout, concrete profile sizes and deterministic API agreement and acceptance. The model assumes composition, commutation and sign laws of the action, correct validation of honest coefficients and a deterministic XOF. It does not interpret the C memory model or prove that the physical isogeny implementation realizes those laws.

[Build and small exchange](evidence/c90.txt) · [Arithmetic comparisons](evidence/FIELD.txt) · [Packing and SHAKE](evidence/CODEC.txt) · [Affine comparisons](evidence/AFFINE.txt) · [Exhaustive actions](evidence/ACTIONS.txt) · [Prime certificates](evidence/primes.txt) · [Sanitizers](evidence/sanitizers.txt) · [Memcheck](evidence/memcheck.txt)

The [byte loop proofs](assurance/codec/README.md) relate the model of the C accumulator, quotient loop and salt check to the canonical parser. [The SHAKE256 proofs](c90/verification/keccak/README.md) connect split words, all 24 Keccak rounds, the sponge and the deterministic byte API. CBMC separately checks C round equations and message framing for the KEM widths.

The [framing checks](c90/verification/framing/README.md) cover the message sampler iteration, byte-level encryption sequence and parsing. Lean proves the 256-step composition under the one-step contract. The [guard checks](c90/verification/guards/README.md) cover null pointers and arbitrary lengths and profile numbers in their harness. The [API decision checks](c90/verification/dispatch/README.md) cover the copied API bodies with symbolic helper results. The [bounded control model](c90/verification/control/README.md) checks selection, failure priorities, output clearing and re-encryption comparison under its caller contracts. The [Montgomery model](c90/verification/arithmetic/README.md) proves digit and reduction identities and checks the actual C context constants. The [finite sampling proofs](assurance/sampling/README.md) establish equal counts of eligible first choices for uniform tapes. [The distribution package](assurance/distributions/README.md) checks the exact sampler-only discrepancy, finite ideal tables, [conditional spread](assurance/spread-certificate/README.md) and the arithmetic of both HHM bounds.

The [bounded exchange theorem](c90/verification/exchange/README.md) connects successful message selection and encryption with acceptance when both required receiver computations finish. The [Frama-C Eva analysis](c90/verification/eva/README.md) reported zero alarms across its 72 scoped runs. Another [72 analyses of APIs and group operations](c90/verification/composition/README.md) and [eight i386 radix runs](c90/verification/radix/results/i386.tsv) reported zero alarms. The scope includes call contracts and restrictions on storage, profile parameters and arithmetic. Some branches are unreachable within these drivers.

The [bounded model-checking suite](c90/verification/bmc/README.md) passed 20 CBMC drivers on each of LP64 and ILP32. The [binary review](c90/verification/binary/README.md) records two branch sites per pinned object build requiring additional interpretation. Its Lean lemmas explain those sites under stated assumptions. They do not prove a global constant-time property.

The small-field Memcheck test requires Valgrind with development headers. It marks entropy and the decapsulation secret as undefined during selected calls and makes outputs public only on return. It exercises a successful exchange and a modified ciphertext on both limb configurations. The sanitizer and Memcheck results apply to the executions shown. Universal memory safety, binary constant time and an end-to-end equivalence theorem between the C and Lean programs remain open.

The [EasyCrypt replay](assurance/easycrypt/CHECKS.txt) checks 42 classical lemmas and rejects a separate false statement. The two-stage bound counts direct challenge-message H queries, matching decapsulation queries before the reveal and exceptional events in the bounded implementation. The [single-attempt proof](assurance/easycrypt/Failure.ec) allows a private setup gate and rejection on local receiver failures. It leaves the relevant probabilities explicit.

The written single-recipient IND-CPA and IND-CCA bounds use a generated prediction premise and independent ideal hash oracles. They apply to the stated ideal algorithms under their hypotheses. The bounded evaluator can report failure. Its behavior on all tapes, accounting for failure probabilities, the concrete SHAKE256 instantiation, external review, global originality and deployment readiness remain separate obligations.
