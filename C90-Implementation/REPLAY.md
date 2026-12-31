# Reproducing the verification record

Use a fresh checkout of this repository. Keep the `research-isogenies/round18` folder alongside `C90-Implementation`. The public KEM fixtures and the independent small-field oracle live there. Run the commands below from `C90-Implementation`. The C library and its pre-generated C tests can also be compiled separately. The complete review suite needs additional developer tools.

| Command | Scope and dependencies |
| --- | --- |
| `sh replay.sh fast` | GCC-compatible C90 compiler, Make, ar, cmp, Python 3.10+ and a Unix-like host. Builds the code, checks the single-file distribution and fixtures, exercises the tiny exchange and errors, and runs the arithmetic, SHAKE256 and codec oracles |
| `sh replay.sh packages` | Clean archive and single-file builds with GCC 14.2 and Clang 19.1, nm, GNU Make and ar. Set `CLANG` for a different path to Clang 19 |
| `sh replay.sh vectors` | Full-size core and checked-wrapper exchanges, exhaustive small-field checks, 11 Python reference tests and instrumented trace regeneration. Use public test inputs only |
| `sh replay.sh extended` | Repeat the host 16-bit-limb, ASan/UBSan and static i386 exchanges and the single-file checked Clang exchanges. Requires GCC, 32-bit development libraries, `qemu-i386` or the native equivalent, and Clang 19 |
| `sh replay.sh memcheck` | Run the [marked-input checked interface](c90/verification/ct/README.md) through the tiny and all three full profiles. Allow several hours on one CPU. Recorded compiler and Valgrind versions are compared |
| `sh replay.sh lean` | Standard-library proofs with Lean 4.19.0, GNU sha256sum and an LP64 C compiler. Includes the Keccak, sponge and full digit-array arithmetic and indexed radix conversion proofs. Each group builds local dependencies in a fresh directory |
| `sh replay.sh mathlib` | Lean 4.19.0, Lake, Git, Python with pycparser 3.00 and a C preprocessor. Requires the pinned Mathlib dependency graph. The script builds the necessary modules and rechecks the generated ladder and recorded visits. Also replays finite distributions, spread implications, the limb-to-field bridge, public order test, geometry and [array validator](c90/verification/abscissa/README.md) proofs |
| `sh replay.sh helpers` | Run after the Mathlib build. Prints dependencies of additional helper theorems using temporary source copies with reporting commands inserted. Then checks the saved evidence for consistency |
| `sh replay.sh tools` | Core and checked-interface runs with GCC, AddressSanitizer and UndefinedBehaviorSanitizer, Valgrind 3.24.0 with headers, the [pinned GCC and binutils](c90/verification/binary/README.md), Lean 4.19.0, [Frama-C Eva](c90/verification/eva/README.md), [CBMC 6.11.0](c90/verification/bmc/README.md) and appropriate development headers for both ABIs |
| `sh replay.sh tape` | Single-use C90 buffer tests including last draws. Requires GCC, Clang, sanitizer support, i386 toolchain, emulator and CBMC. The full tests are slow |
| `sh replay.sh codec-init` | Initialization of byte arithmetic, encoding and hash framing with WP and CBMC |
| `sh replay.sh shake-init` | SHAKE256 state and output initialization and point-parameter framing, with WP and typed CBMC comparisons |
| `sh replay.sh validation-init` | Recursive validation, index prefixes and product state with WP |
| `sh replay.sh tape-split` | [i386 profile 256 operations](c90/tape/I386-256.txt) checked against the public fixtures in three separate processes. Uses `CC32` and `I386_RUNNER` |
| `sh replay.sh tape-init` | Checked cursor, typed wrapper, erasure and repeated reads with [WP](c90/verification/tape-init/README.md) |
| `sh replay.sh provider` | [CBMC checks](c90/verification/provider/README.md) from both full-size tape wrappers through the real callback and sampler decisions |
| `sh replay.sh big-endian` | [s390x cross-build and emulation](c90/verification/big-endian/README.md) with `BE_CC`, `BE_RUN` and CBMC |
| `sh replay.sh source-flow` | Recompute the three C dependency graphs, check their agreement and replay the Lean certificates and rejection tests |
| `sh replay.sh byte-loops` | CBMC, goto-cc and goto-instrument 6.11.0 for five inductive byte-loop checks on two layouts |
| `sh replay.sh sampler-wp` | [Sampling, key generation and decision checks](c90/verification/sampler-wp/README.md). Set `CVC4` for the independent bit-vector identity |
| `sh replay.sh deductive` | [C contracts](c90/verification/deductive/README.md), projected syntax comparisons, CBMC bridges, Eva context runs and WP on four machine models. Allow several hours |
| `sh replay.sh game-lift` | [Additional classical games](assurance/game-lift/README.md), source checks and controls with EasyCrypt r2026.10 and Z3 4.12.6 |
| `sh replay.sh inventory` | Check the publication manifest and stored proof records, regenerate the summary and compare it with the published inventory |
| `sh replay.sh easycrypt` | Replay all three classical game files with [EasyCrypt and Why3](assurance/easycrypt/README.md) and check that a false lemma fails |
| `sh replay.sh objects` | Rebuild and compare the optimized x86-64 [library](c90/verification/trace/README.md) and [checked wrappers](c90/verification/checked-trace/README.md), regenerate Lean certificates and check both sets, including the [write ranges and profile contexts](c90/verification/ranges/README.md), [stack-use bounds](c90/verification/stack-use/README.md) and [read and argument checks](c90/verification/reads/README.md) |
| `sh replay.sh calls` | Check wrapper, [guard](c90/verification/guards/README.md), [dispatch](c90/verification/dispatch/README.md), [paired H results](c90/verification/decision/README.md), [framing](c90/verification/framing/README.md), round and sponge drivers. Use CBMC 6.11.0, Z3 4.12.6 and GCC multilib headers |
| `sh replay.sh composition` | Recompute the [API and group action analyses](c90/verification/composition/README.md) with Frama-C Eva 25.0-beta and the compact index step with CBMC 6.11.0 |
| `sh replay.sh radix` | Replay [radix conversion](c90/verification/radix/README.md) with the arithmetic toolchain and Frama-C Eva 25.0-beta. Compare the raw results, including the i386 library specification diagnostics |
| `sh replay.sh arithmetic` | Compare complete [limb](c90/verification/limbs/README.md) and [field bridge](c90/verification/zmod/README.md) CBMC records with fresh runs. Requires Z3 4.13.3 and the same CBMC installation |
| `sh replay.sh all` | Run every group serially. Allow several hours, especially for full-size exchanges, proof compilation and solver runs |

The scripts stop on a failing command. `extended` and `memcheck` compare each fresh run with its own archived output. No script turns a missing tool into a passing result. To replay a single proof, use the relevant `check.sh` listed in its directory. Proof groups have separate namespaces and paths. In particular, the two `Chord.lean` models use different representations, so do not place both on the same Lean search path.

## C source coverage

Run `python3 -IB assurance/c_inputs.py` to list each C unit and header, its role and the relevant replay groups. The [coverage inventory](assurance/c_inputs.py) checks every listed file against the publication manifest and separately matches the library and wrapper inputs with their pinned object reviews. Four negative controls run only on temporary copies. They introduce an extra source file, change the wrapper, update the manifest without updating the object review, and remove a required source. Each must be rejected. This detects drift. A new source needs its own mapping and an actual successful replay before it can inherit a result.

For long replays, use a fixed commit in a separate checkout. Updating a script or its inputs while a shell is reading them can invalidate a run. Rebuild and compare the logs for the updated source in a fresh directory.

## Matching the recorded tools

For cross-compilation, `CC32` may point to a multilib compiler wrapper and `I386_RUNNER` to an emulator. An explicitly empty `I386_RUNNER` executes a native 32-bit binary. The full checked driver accepts `CLANG`. Use `CC`, `CBMC`, `FRAMAC` and `EASYCRYPT` to select tools where supported. The binary trace replay pins its own compiler path. For a combined run keep Z3 4.12.6 on PATH and point `ARITH_Z3_DIR` at the directory containing Z3 4.13.3. EasyCrypt uses its Why3 configuration. The recorded compiler, solver versions, source digests and raw properties can affect byte comparisons. A difference should be reviewed before replacing a log. The project requires the same Python packages for regenerated source checks as for the Mathlib proof build.

The deductive groups use Frama-C 25.0-beta (Manganese), Why3 1.5.1, Z3 4.13.3 and CVC4 1.8. `FRAMAC_WP` selects a WP launcher with RTE and JSON reporting. `FRAMAC_CONTEXT` can select a separate Eva launcher for the context comparisons. Configure Why3 so that the requested versions are the ones actually selected. The [private action replay](c90/verification/action-links/README.md) belongs to `mathlib`. Its CBMC probes belong to `calls`. The 53-function callback graphs belong to `objects`.

## Interpreting the logs

A Lean report from `#print axioms` records dependencies of a named declaration. Repeated dependencies appear in several group logs. Inspect the types of the declarations to see their hypotheses. The number of printed reports is not a measure of whole-program coverage. The Std and Mathlib replays use `-DwarningAsError=true` for local sources. The public test records and C-exported constants are inputs to checked statements. Their faithful extraction from the intended execution remains part of the evidence chain.

The CBMC harnesses check selected entry points, sizes and machine models with unwind assertions. The Eva reports describe runtime-error checks at selected function boundaries. The Valgrind and sanitizer tests are dynamic. The scalar assembly review pins compiler flags and includes a conservative report with sites requiring separate analysis. A different compiler, CPU, build mode or instrumentation needs its own evaluation.

The two [Std](assurance/helpers-std.txt) and [Mathlib](assurance/helpers-mathlib.txt) helper inventories cover named theorems and lemmas identified by the source patterns in [helper_audit.py](assurance/helper_audit.py) that lack their own dependency request. The script inserts only reporting commands into temporary files. Repeated dependencies from prior groups are excluded from the helper inventories. Run `python3 -IB audit.py` to compare source markers and logs, check generated Lean files and validate the run summaries. This consistency audit is independent of rerunning the solvers.

## Paper and integrity

The [review manuscript](review/Chord-v1-review.pdf) and the supplement describe earlier snapshots of this reconstruction. Use the [current ledger](VERIFICATION.md) for subsequent results. Rebuild it with `python3 review/build.py` using ReportLab 4.4.9 and DejaVu Sans and Serif. The [four-page verification supplement](review/Chord-v1-supplement.pdf) uses `python3 review/supplement.py` with the same dependencies. Both scripts accept `DEJAVU_DIR` if the fonts are outside Debian’s default location.

Use `sha256sum -c SHA256SUMS` to check the publication manifest from this directory. The manifest covers this release and the Round 18 reference files used for replay. It excludes itself, generated object files, the compiler and external packages. The [older digests](evidence/previous-c90.sha256) are separately labeled for the historical comparison and will report differences.
