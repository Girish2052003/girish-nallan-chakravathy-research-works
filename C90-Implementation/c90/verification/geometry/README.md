# Affine geometry for the public order validator

[CertifiedScan.lean](CertifiedScan.lean) connects the [field primality certificates](../../../assurance/fields/README.md) to the existing [order validator](../validation/README.md). The results `Chord.Affine.profile128`, `profile192` and `profile256` instantiate the exact prime lists. They derive the curve and twist order sum and construct the `Geometry` witness required by [profile_order](../validation/CoordinatesScan.lean).

Under the group and Hasse premises below, the modeled order loop accepts exactly when both groups have order `p + 1`. Every scan coordinate from 2 through `p − 1` has exactly one nonidentity component, and its abscissa is the coordinate being scanned.

## Mathematical model

Put `F = ZMod p` and `f(x) = x³ + A x² + x`. The two sides use `B y² = f(x)`, with `B = 1` on the curve and `B = −1` on the twist. A rational point is either one distinguished point at infinity or a pair of field elements satisfying that equation.

* [RationalFibers.lean](RationalFibers.lean) derives Fermat's identity from the unit group cardinality. Since each profile prime is 3 modulo 4, −1 is a nonsquare. Every nonzero right-hand side has exactly two opposite roots on one side and no roots on the other. When the right-hand side is zero, each side has its single root zero. Thus every abscissa contributes exactly two points across the two sides. The two points at infinity give a total of `2(p+1)`.
* [Tangent.lean](Tangent.lean) uses the inversion and tangent formulas described below. An affine point at `x=0` has ordinate zero and equals its own inverse. At `x=1` the point either has ordinate zero or the tangent slope equals y. In the latter case its double has abscissa zero. These points and the point at infinity are all killed by four.
* [ScanRepresentatives.lean](ScanRepresentatives.lean) chooses an arbitrary root on each side when one exists. A side with no root contributes its group identity. For every scanned point the chosen ordinate agrees up to sign. This gives geometric witnesses on both projections. Under the nonsquare discriminant condition, a nonzero x with `f(x)=0` would give `(2x+A)² = A²−4`, which is impossible. The scan therefore never needs to interpret a shared zero fiber.
* [CertifiedScan.lean](CertifiedScan.lean) applies the earlier validator theorem with the derived sum and geometry. Its `Statement` spells out the hypotheses and the resulting acceptance equivalence for a profile.

## Remaining premises

The input consists of finite commutative groups for the two sides and a `Chart` for each one. The chart is a bijection from the affine solutions plus infinity to the group. It sends infinity to the identity and the ordinate change `y ↦ −y` to group negation. For a nonzero ordinate it assumes the usual affine doubling law for the abscissa,

```
λ  = (3x² + 2Ax + 1) / (2By)
x₂ = Bλ² − A − 2x.
```

The discriminant condition is `∀ z ∈ F, z² ≠ A²−4`. Hasse's bound on the curve is assumed in the same integer form as the validator, `Gap(#G,p+1)² ≤ 4p`. The group construction, group laws and Hasse's theorem are outside this proof. Neither an order sum nor a `Geometry` argument is required from the caller of the combined theorem.

These are functional statements about the mathematical order test. The C routine [ch_valid](../../action.c#L340) uses projective x-only arithmetic. Applying the theorem to compiled executions still requires correspondence of its input and discriminant tests, field representation, projective operations, scalar multiplication, zero checks, traversal and failure handling. The mathematical root selector is noncomputable and serves only to interpret the abscissae. No performance, timing or security claim follows from this result.

## Replay

Run `sh check.sh` here with Lean 4.19.0 and the [pinned Mathlib project](../../../assurance/formal/README.md). The script uses the same local paths as [the validator replay](../validation/check.sh), checks the field certificates and recompiles the four geometry modules in a fresh directory. It treats warnings as errors and defaults to two Lean threads.

[CHECKS.txt](CHECKS.txt) records the Lean version and all dependency reports. The 40 local reports cover 37 theorems and the three geometric witness constructions. The only logical dependencies allowed in these reports are propositional extensionality, classical choice and quotient soundness. The mathematical premises remain explicit theorem arguments.
