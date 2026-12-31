# Reproducing the verification record

Use a fresh checkout of this repository. Keep the `research-isogenies/round18` folder alongside `C90-Implementation`. The public KEM fixtures and the independent small-field oracle live there. Run the commands below from `C90-Implementation`. The C library and its pre-generated C tests can also be compiled separately. The complete review suite needs additional developer tools.

| Command | Scope and dependencies |
| --- | --- |
| `sh replay.sh fast` | GCC-compatible C90 compiler, Make, ar, cmp, Python 3.10+ and a Unix-like host. Builds the code, checks the single-file distribution and fixtures, exercises the tiny exchange and errors, and runs the arithmetic, SHAKE256 and codec oracles |
| `sh replay.sh vectors` | Long-running full-size KATs, exhaustive small-field checks, 11 Python reference tests and instrumented trace regeneration. Use public test inputs only |
| `sh replay.sh lean` | Standard-library proofs with Lean 4.19.0, GNU sha256sum and an LP64 C compiler. Each group builds local dependencies in a fresh directory |
| `sh replay.sh mathlib` | Lean 4.19.0, Lake, Git, Python with pycparser 3.00 and a C preprocessor. Requires the pinned Mathlib dependency graph. The script builds the necessary modules and rechecks the generated ladder and recorded visits |
| `sh replay.sh helpers` | Run after the Mathlib build. Prints dependencies of additional helper theorems using temporary source copies with reporting commands inserted. Then checks the saved evidence for consistency |
| `sh replay.sh tools` | GCC with AddressSanitizer and UndefinedBehaviorSanitizer, Valgrind 3.24.0 with headers, the [pinned GCC and binutils](c90/verification/binary/README.md), Lean 4.19.0, [Frama-C Eva](c90/verification/eva/README.md), [CBMC 6.11.0](c90/verification/bmc/README.md) and appropriate development headers for both ABIs |
| `sh replay.sh all` | Runs all six groups. The proof build and the long C checks can each take many minutes |

The scripts stop on a failing command. No script turns a missing tool into a passing result. To replay a single proof, use the relevant `check.sh` listed in its directory. Proof groups have separate namespaces and paths. In particular, the two `Chord.lean` models use different representations, so do not place both on the same Lean search path.

## Interpreting the logs

A Lean report from `#print axioms` records dependencies of a named declaration. Repeated dependencies appear in several group logs. Inspect the types of the declarations to see their hypotheses. The number of printed reports is not a measure of whole-program coverage. The Std and Mathlib replays use `-DwarningAsError=true` for local sources. The public test records and C-exported constants are inputs to checked statements. Their faithful extraction from the intended execution remains part of the evidence chain.

The CBMC harnesses check selected entry points, sizes and machine models with unwind assertions. The Eva reports describe runtime-error checks at selected function boundaries. The Valgrind and sanitizer tests are dynamic. The scalar assembly review pins compiler flags and includes a conservative report with sites requiring separate analysis. A different compiler, CPU, build mode or instrumentation needs its own evaluation.

The two [Std](assurance/helpers-std.txt) and [Mathlib](assurance/helpers-mathlib.txt) helper inventories cover named theorems and lemmas identified by the source patterns in [helper_audit.py](assurance/helper_audit.py) that lack their own dependency request. The script inserts only reporting commands into temporary files. Repeated dependencies from prior groups are excluded from the helper inventories. Run `python3 -IB audit.py` to compare source markers and logs, check generated Lean files and validate the run summaries. This consistency audit is independent of rerunning the solvers.

## Paper and integrity

The [review manuscript](review/Chord-v1-review.pdf) is a new document for this reconstruction. Rebuild it with `python3 review/build.py` using ReportLab 4.4.9 and DejaVu Sans and Serif. The script accepts `DEJAVU_DIR` if the fonts are outside Debian’s default location.

Use `sha256sum -c SHA256SUMS` to check the publication manifest from this directory. The manifest covers this release and the Round 18 reference files used for replay. It excludes itself, generated object files, the compiler and external packages. The [older digests](evidence/previous-c90.sha256) are separately labeled for the historical comparison and will report differences.
