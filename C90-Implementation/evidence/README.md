# Evidence index

The records here are outputs from the reconstruction. The [verification supplement](../review/Chord-v1-supplement.pdf) explains how to interpret them. See [provenance](../RECOVERY.md) for what could be compared with the earlier build. Commands below run from the parent `C90-Implementation` directory.

| Record | Replay | What the result means |
| --- | --- | --- |
| [GCC 14.2](packages-gcc.txt) and [Clang 19.1](packages-clang.txt) | `sh replay.sh packages` | Fresh C90 builds, core and checked single-file comparisons, light exchanges at both digit widths and archive function names checked with nm |
| [Baseline strict C90 builds](c90.txt) | `make -C c90 check fixtures` | GCC accepted the module and single-file builds under `-std=c90 -pedantic-errors -Wall -Wextra -Werror`. Includes small-field exchanges, errors and fixture checks |
| [Full-size exchanges](full-size.txt) | `make -C c90 full` | Each profile matched the public fixture for the generated public and secret keys, ciphertext and shared key. The receiver agreed. The saved lines are the full-size checks from individual profile runs |
| [Field comparisons](FIELD.txt) | `python3 -IBS c90/tests/check_field.py` | 3,534 operand pairs across both widths, with independent Python integer checks |
| [Byte and hash comparisons](CODEC.txt) | `python3 -IBS c90/tests/check_codec.py` | SHAKE256 comparisons against `hashlib`, packing, splitting, sampling, translations, decapsulation parser decisions and folding |
| [Tiny field sweep](TINY-FIELD.txt) | `make -C c90 tiny-field` | 175,561 residue pairs for addition, subtraction and Montgomery multiplication with all three output layouts per limb width |
| [Affine scalar comparisons](AFFINE.txt) | `make -C c90 affine` | 417 nonsingular coefficients × 420 inputs including infinity × 26 scalars × 2 representations on each limb width |
| [Action comparisons](ACTIONS.txt) | `make -C c90 actions` | 419 validator decisions and 27 admissible coefficients × 4,096 signed tapes per limb width. The test table is generated from the independent affine Vélu code |
| [Fresh exchange](fresh-128.txt) | `c90/chord_demo 128 /dev/urandom` after building | One regular library run using the OS entropy source. It prints no secrets |
| [Reference tests](reference.txt) | `python3 -BS -m unittest -v test_chord test_chord_agreement` from the Round 18 directory | Existing reference tests, including all 44,100 messages with both signs of the small worked recipient |
| [Instrumented vectors](instrumented.txt) | `python3 -IBS c90/verification/visits/replay.py` | 33 observed action calls with 68,508 visits. The stored rows include exponents from public fixtures |
| [Prime checks](primes.txt) | `python3 -IBS ../research-isogenies/round18/check_primes.py` | Independent executable certificate replay. The [Lean proof](../assurance/fields/README.md) has its own witnesses and soundness theorem |
| [Full-size sanitizers](asan-full.txt) | `CC=gcc sh c90/tests/extended.sh asan` | GCC 14.2 with AddressSanitizer and UndefinedBehaviorSanitizer. All production profiles and the small field matched, with no diagnostics |
| [Clang 19.1, checked single file](clang-checked.txt) | `CC=clang-19 sh c90/tests/extended.sh checked` | Same output as the [GCC multi-file driver](../c90/checked/FULL.txt), including the final usable recipient and message draws |
| [Host, 16-bit limbs](small-full.txt) and [i386](i386-full.txt) | `sh replay.sh extended` | All profiles matched the same four fixture values on x86-64 with `CH_SMALL` and on an emulated ILP32 build |
| [Checked Memcheck, tiny](memcheck-checked-0.txt), [128](memcheck-checked-128.txt), [192](memcheck-checked-192.txt) and [256](memcheck-checked-256.txt) | `sh replay.sh memcheck` | [Marked provider bytes and secret key](../c90/verification/ct/README.md), complete exchange and fixture checks with no reported Memcheck error |
| [ASan and UBSan](sanitizers.txt) | `make -C c90 sanitize` | No diagnostic on the light suite in the two builds |
| [Memcheck](memcheck.txt) | `sh c90/verification/ct/run.sh` | No Memcheck error on the two tiny-profile executions with marked entropy, secret input and declassification at API return |

## Runtime checks by model

The [initial Eva records](../c90/verification/eva/README.md) contain 72 scoped analyses. The second matrix covers [36 API programs](../c90/verification/composition/API.txt) and [36 action and validation programs](../c90/verification/composition/GROUP.txt). The [i386 radix group](../c90/verification/radix/results/i386.txt) adds eight. These 152 driver executions overlap. Their zero-alarm results cover reached operations under the [specific contracts](../c90/verification/composition/README.md) and library models. The i386 radix log includes diagnostics about unsupported standard-library logic terms.

## Known-answer test details

[The fixture generator](../c90/tests/vectors.py) reads the profile JSON files from [Round 18](../../research-isogenies/round18/) and checks H with `hashlib.shake_256`. The tiny example has a separate fixed record. [The C harness](../c90/tests/kat.c) uses deterministic callbacks that repeat the public test tape on each of the two draws and the chosen message on each of the 256 draws. It checks all field lengths and uses byte comparisons on the complete serialized objects. The fixture header remains usable without Python.

The first full-size executions preceded a comment edit in `chord.c` and a test-command argument check in `kat.c`. The follow-up instrumented executions use the updated source. The direct full-size comparisons establish interoperability on these public examples, without a distributional or security inference.

## Host and instrumentation

The static i386 executable used GCC 14.2.0-19 with `-m32 -static -O3`, Debian glibc multilib files from 2.41-12+deb13u5 and QEMU i386 10.0.13. It ran on an x86-64 host. Emulation supplies evidence for the 32-bit program's behavior on those inputs. The host sanitizer run and compiler-specific object analyses are separate. A first host small-limb driver produced the expected lines but failed when the shell script changed during execution. Only the successful, fixed-source replay is counted here.

The original C build used GCC 14.2 on x86-64 Linux with eight-bit bytes and LP64. The `CH_SMALL` switch exercises the 16-bit digit implementation on this host. For the Memcheck runs, Valgrind 3.24.0 and the matching local Debian glibc loader and debug-symbol packages were used. The runtime search paths were local to that build. The report retains the compiler and Valgrind versions. The checker uses Memcheck's undefined-value tracking, so the results depend on that analysis and the exercised paths. No timing distribution or latency claim is made.

## Additional C90 proof and replay records

The [C90 verification ledger](../VERIFICATION.md) links each proof family to its exact inputs and assumptions. The [deductive records](../c90/verification/deductive/results/) contain property names, multiplicities and hashes. [Context comparisons](../c90/verification/deductive/CONTEXT.txt) bind the initializer to the numerical constants extracted from Lean. [Big-endian transcripts](../c90/verification/big-endian/RESULTS.txt) and [tape results](../c90/tape/README.md) provide additional execution evidence.

The [inductive byte-loop report](../c90/verification/byte-loops/RESULTS.txt) deliberately preserves six diagnostic failures from a separate unsigned-overflow policy. Each identifies an expected mask subtraction. The normal verification uses the C rules for unsigned wrap. The replay compares both outputs and requires a changed zeroing store to fail a preservation check. These diagnostics are excluded from the count of successful properties.

## Scope of the execution replay

The extended core and checked records come from the earlier release at [0fca126](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/0fca1267925519abd67deeca60455886b209dd85). The C sources they use are unchanged. Replays matched the small-limb and ASan/UBSan core runs, the Clang checked single-file run, all four Memcheck runs and the full vector suite. A repeat of the older i386 core test was interrupted. The prior [i386 result](i386-full.txt) remains the evidence for that configuration. The [new tape runs](../c90/tape/README.md) have a separate record.
