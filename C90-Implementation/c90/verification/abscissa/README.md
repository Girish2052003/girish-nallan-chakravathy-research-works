# Public validation from Montgomery digits to group orders

[ArrayDeployment.lean](ArrayDeployment.lean) connects a functional digit model of [ch_valid](../../action.c#L336) to an exact order criterion for the three research profiles. The theorem is conditional on the curve group laws and Hasse bound stated below. No computation of an entire large field scan is needed to check the proof.

Let the field be `F = ZMod p`, the limb radix be `B`, the active limb count be `n` and the Montgomery factor be `R = Bⁿ`. A full-capacity input array with limbs below `B` has ordinary unsigned value `a`. Its decoded coefficient is `A = a/R` in the field. Define `G` by the curve and `T` by its quadratic twist.

```text
Modeled public validation accepts
    iff a < p
    and there is no z in F with z² = A² − 4
    and #G = p + 1
    and #T = p + 1.
```

[Meaning](ArrayDeployment.lean) gives this statement for arbitrary full-capacity inputs. The proof of [accepted_encoded](ArrayDeployment.lean) removes the redundant integer range check for an input built using the verified Montgomery encoder. The group charts in `Meaning` are required only for coefficients with nonsquare discriminant. The entry guard lemmas independently reject invalid degree counts, inputs at or above the modulus, square discriminants and the singular values `A = ±2`.

## Concrete instances

The names below are in `Chord.Abscissa.Array`. Each theorem returns a `Supported` certificate combining the generated degree list, field primality, layout checks and the criterion for `Source.run`. The profile numbers identify test configurations. They carry no security-level conclusion.

| Profile | Field bits | 32-bit limbs, 64-bit accumulator | 16-bit limbs, 32-bit accumulator | 16-bit limbs, 64-bit accumulator |
|---|---:|---|---|---|
| 128 | 520 | `native128` | `short128` | `small64_128` |
| 192 | 777 | `native192` | `short192` | `small64_192` |
| 256 | 1030 | `native256` | `short256` | `small64_256` |

The [degree generator](ArrayFactors.lean) checks the odd trial divisions using the public top and last values. The [initialization proofs](ArrayInitialization.lean) derive the order-minus-one modulus array, bit count, limb counts, capacity, Montgomery factor calculation and doubling loops for one, two and the squared radix. The Hensel recurrence uses unsigned wrap and the low-limb mask. Its values are checked on each layout. The [underlying field contexts](../zmod/Concrete.lean) use the [checked parameter schedules](../limbs/Schedules.lean).

## What the proof checks

1. **Affine and projective coordinates.** [Representation.lean](Representation.lean) interprets a live pair `(X,Z)` by `X = xZ` at a finite point and by `Z = 0` at infinity. It covers every nonzero scale. Two group points represented by the same pair agree up to negation. [TangentsSecants.lean](TangentsSecants.lean) proves the polynomial identities used to translate the affine tangent and secant rules.
2. **Doubling and differential addition.** [Doubling.lean](Doubling.lean) proves that the projective doubling formula represents twice the point. [Differential.lean](Differential.lean) handles distinct abscissae, opposite points and infinity. For valid inputs with the specified difference, [Exceptional.lean](Exceptional.lean) proves that the raw differential output is `(0,0)` exactly when the difference has zero X or zero Z.
3. **Scalar multiplication.** [Consecutive.lean](Consecutive.lean) tracks consecutive group multiples after every scalar prefix. The exceptional base cases are restored by parity and infinity selection. [WordBits.lean](WordBits.lean) and [ScalarBits.lean](ScalarBits.lean) prove the bit length, descending bit reads, parity and early failure on scalar zero. [ArrayLadder.lean](ArrayLadder.lean) and [ArrayCall.lean](ArrayCall.lean) lift the projective formulas to the actual little-endian digit arithmetic from the [limb](../limbs/README.md) and [residue-field](../zmod/README.md) proofs.
4. **Entry checks.** [ArrayChecks.lean](ArrayChecks.lean) proves signed comparison from both borrow scans and the unsigned OR-fold zero test. [ArrayCurve.lean](ArrayCurve.lean) proves the canonical active prefix, both halvings of the initial parameter and the character test on `A²−2−2`. [ArrayControl.lean](ArrayControl.lean) derives the public exponent from the order array by division and subtraction. It checks descending bit reads and both zero tests in the Legendre result, and proves agreement of the acceptance branch with the profile schedule.
5. **Collector and threshold.** [CurveTwist.lean](CurveTwist.lean) interprets an abscissa on its active group component. [ProjectiveTraversal.lean](ProjectiveTraversal.lean) and [OrderLoop.lean](OrderLoop.lean) relate the projective traversal to the order proof using a mathematical list of successful leaves. [ArrayScalars.lean](ArrayScalars.lean) proves exact degree products and the full-square comparison with `4p`. [ArrayState.lean](ArrayState.lean), [ArrayCollect.lean](ArrayCollect.lean) and [ArrayAttempt.lean](ArrayAttempt.lean) prove the corresponding short-circuit execution with a digit accumulator. The upper half is visited first. Success or rejection returns immediately, before the second child. A nonidentity leaf with zero X is rejected. An empty unseen list rejects. The seen state is indexed by distinct prime values in this model.
6. **Public scan.** [ArrayScan.lean](ArrayScan.lean) connects the repeated Montgomery increment to the field scan beginning at two. [ArrayValidator.lean](ArrayValidator.lean) supplies a decreasing bound, proves that additional fuel cannot change the result, and composes the order check with the guards. [ArrayProfiles.lean](ArrayProfiles.lean) discharges size, primality, factorization and capacity obligations for the three lists, using the [geometry](../geometry/README.md), [order](../validation/README.md) and [field](../../../assurance/fields/README.md) certificates.

## Mathematical premises

The [curve charts](../geometry/Tangent.lean) model `b y² = x³ + A x² + x`, with `b = 1` on the curve and `b = −1` on the twist. They give a bijection from all affine solutions plus infinity to a finite commutative group. Infinity maps to zero and changing the sign of the ordinate maps to group negation. The assumed abscissa rules are

```text
Doubling at y ≠ 0       λ = (3x² + 2Ax + 1) / (2by)
                        x(2P) = bλ² − A − 2x

Secant at x ≠ x'        λ = (y − y') / (x − x')
                        x(P+Q) = bλ² − A − x − x'.
```

The remaining numerical premise is Hasse's bound on the curve in the form `Gap(#G,p+1)² ≤ 4p`. The order sum and the geometric coverage of the scan are derived. The proof does not construct an elliptic-curve group from first principles or prove Hasse's theorem.

## Source and execution boundary

[source.py](source.py) parses the two C translation units in three preprocessing configurations. It translates the straight-line calls of `start_curve`, `twice`, `differential` and the discriminant calculation to digit expressions with explicit intermediate assignments. [ArraySource.lean](ArraySource.lean) proves those expressions agree definitionally with the digit models. The source-derived entry template uses the independently reconstructed Legendre schedule. `Source.run_eq` proves that this gives the same acceptance result as `valid`.

[Reviewed.sha256](Reviewed.sha256) detects changes to the normalized syntax of 30 relevant functions in each configuration. The replay also regenerates the [existing projective ladder](../projective/LadderCode.lean). The frontend, simulated headers, call contracts and mapping of control flow to Lean remain trusted. In particular, the collector and scan use reviewed functional control templates. They represent C indices by distinct prime values and model masked selection by its selected value. A digest check detects drift in the reviewed routines. It supplies no semantic proof of the C translation.

The result concerns the public validator's functional value. It leaves pointer aliasing, storage and object lifetimes, C abstract-machine execution, compiler behavior, timing, resource feasibility of the worst-case scan, private isogeny action, KEM reductions and computational security outside its claim.

## Replay

Run `./check.sh` here with Lean 4.19.0, the [pinned Mathlib workspace](../../../assurance/formal/README.md), a C90 preprocessor, Python 3 and pycparser 3.00. The script compares both generated Lean modules, compiles all local dependencies in a fresh temporary directory, uses two Lean threads and treats warnings as errors. It writes the reports to standard output. [CHECKS.txt](CHECKS.txt) records the replay including dependency modules and 187 local theorem reports across 28 Lean files.

All local theorem statements include their mathematical hypotheses explicitly. Their reported logical dependencies are confined to propositional extensionality, classical choice and quotient soundness.
