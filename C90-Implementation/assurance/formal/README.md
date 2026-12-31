# Projective action and mathematical proofs

This package uses Lean 4.19.0 and pins Mathlib and its dependencies in [lake-manifest.json](lake-manifest.json). Install pycparser 3.00 in the Python environment that runs the source extractor. From this directory run `sh check.sh`. Lake needs access to its dependencies or a populated package directory. If the optional binary cache is unavailable, the required Mathlib modules can be built from source.

The replay regenerates two Lean inputs and compares them with their checked-in copies. It then builds the indicated Mathlib imports and checks the local modules in dependency order, writing local object files to a fresh temporary directory. The [recorded output](CHECKS.txt) reports the axioms of selected declarations. The projective, schedule, completion and visit files are located under [c90/verification](../../c90/verification/).

## Proof structure

1. [The field certificates](../fields/README.md) prove primality from concrete witnesses in Lean Std. [Primality.lean](Primality.lean) translates the divisor characterization into Mathlib’s `Nat.Prime` for all three profiles.
2. [Chord.lean](Chord.lean) represents the ring by `ZMod (2*h+1)` and the folded digits by `ZMod (h+1)`. It proves T1–T8 using an abstract action. [Coordinates.lean](Coordinates.lean) proves the quotient bijection and classifies invariant linear rows under the stated determinant condition. [Bridge.lean](Bridge.lean) connects the packet encoding with the acceptance theorem.
3. [Schedule](../../c90/verification/model/Schedule.lean) proves conservation of an abstract signed group accumulator, including skipped visits. [Progress](../../c90/verification/model/Progress.lean) proves that a required magnitude decreases once per available visit until it reaches zero. The public schedule determines the visited indices. Availability may depend on the state.
4. [Agreement](../../c90/verification/extract/Agreement.lean) models the field formula calls in `action.c`. [Carriers](../../c90/verification/completion/Carriers.lean) uses the profile fields and nondegeneracy conditions. [The projective package](../../c90/verification/projective/README.md) covers the ladder, normalization, transport, products and conditional completion. [The stack lemma](../../c90/verification/stack/Depth.lean) bounds the recursive split depth of the collector. It gives no frame-size guarantee.
5. [Recorded visits](../../c90/verification/visits/README.md) supply 33 fixed executions. For each, the checker proves the row conditions and reconstructs the scheduled visits. All rows use public fixture data.

## Assumptions of the final result

In `Sequence.finish_iff`, the state begins with coefficients in the admissible range. Under the module’s hypotheses on valid frames, arithmetic, scalars and kernel lists, the close operation returns the requested abstract group value exactly when every degree has enough ready visits to cover its initial exponent magnitude. The separation conditions and the equality of the geometric updates with the abstract signed degree contributions still require justification for arbitrary C executions. The recorded examples cannot discharge those general obligations.

The Mathlib and [Lean Std](../standalone/README.md) models are separate builds. Both use a module named `Chord`. The scripts isolate local build products to prevent either representation from satisfying imports intended for the other. The portable byte API and the bounded control composition use the Std version.
