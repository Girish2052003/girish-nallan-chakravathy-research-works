# Projective action model

Run `./check.sh` from this directory after preparing the Lean and Mathlib project under `assurance/formal`. The C extraction also needs a C preprocessor and Python with pycparser 3.00.

The script compares `derive.py` output to `LadderCode.lean`. The generator parses the action with 32-bit and 64-bit unsigned-long configurations, checks the reviewed normalized syntax of five functions, and emits value expressions for the ladder, commitment of a selected curve, the public powering loop, and the quotient update. The two configurations must agree. `Reviewed.sha256` contains hashes of normalized function text. The parser, normalization, extraction rules and hand-transcribed primitive calls form part of the trust boundary.

## Scope of the Lean statements

- `Relation` and `Alive` treat the differential relation and its nondegeneracy conditions. `Ladder` uses those lemmas to discuss the ladder's success bit, including the special point forms.
- `Batch` proves the normalized update identity and preservation of nonzero denominators. `Preserve` and `Transport` record conditions on events and separated kernel lists for preservation of valid projective frames. `Steps` and `Instance` make the visit and batch hypotheses explicit.
- `Products` covers exact positive scalar products, the word division invariant and the three factor lists. `Sequence` links the modeled visits and accumulated availability flags to `Schedule` and `Progress`. `finish_iff` characterizes the slot budget needed for the modeled signed accumulator to finish.

The model assumes the primitive field operations carry their usual mathematical values. The visit plans, bit lists, valid inputs and geometric hypotheses must be justified for an actual call. The abstract group accumulator represents the requested degree contributions. The equality between the final curve and that group action, universal completion within the finite budget, C abstract-machine execution, secret independence of the machine trace, and cryptographic security remain separate questions.
