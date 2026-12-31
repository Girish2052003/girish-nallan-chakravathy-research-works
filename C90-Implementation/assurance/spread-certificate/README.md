# Low-bit injectivity and ciphertext spread

[Round 18, Section 5](../../../research-isogenies/round18/CHORD_PROOFS.md#5-spread-for-every-generated-key) uses the [one-vector low-bit lemma](../../../research-isogenies/round18/SECURITY.md#step-2-a-per-key-spread-bound-for-encryption). This package proves that implication in Lean 4 under explicit ideal-class and action hypotheses. Its conclusion supplies `Spread.LowDistinct` to the [finite distribution model](../distributions/README.md).

The numeric profile checks are unconditional. The application to oriented coefficients is conditional on the mathematical interpretation of the action. The probability bounds describe randomized encryption with independent uniform coins. They give no estimate of computational security.

## Checked results

| Profile | Odd candidates through | Final prime | Tape digits n | Salt bits s | Spread exponent γ |
| --- | ---: | ---: | ---: | ---: | ---: |
| 128 | 379 | 701 | 75 | 438 | 512 |
| 192 | 569 | 607 | 104 | 665 | 768 |
| 256 | 739 | 911 | 131 | 894 | 1024 |

The declarations `Chord.ProfileSpread.profile128`, `profile192` and `profile256` in [ProfileSpread.lean](ProfileSpread.lean) check the table parameters and establish the following implications for each profile.

* With the upper three bits of each nibble fixed, all low-bit vectors have distinct oriented coefficients.
* For every folded coefficient the probability is at most `2/2^n`, both for each fixed upper-bit vector and after averaging over it. The folded value zero has probability at most `1/2^n` on a full uniform tape.
* For two independent recipient draws the probability of exhausting the tape budget is at most `(1/2^n)^2`, assuming the modeled arithmetic completes.
* Every particular ciphertext byte string for any fixed public value and message has probability at most `1/2^γ`, with `γ = n+s−1 = 4t`. The bound includes byte strings outside the encryption image.

Each profile's `Result.data`, `generation`, `factors`, `distinct` and `products` fields are statements about fixed numbers and finite lists. The `claims` field takes the ideal laws, split directions and a free oriented action as arguments. The resulting `Claims.oriented` has the type required by [Spread.lean](../distributions/Spread.lean). The theorem `derive` allows another tape interpreter if it agrees on every oriented coefficient.

## Proof structure

1. [Generated.lean](Generated.lean) gives inductive semantics for the nested loops in [the public profile setup in field.c](../../c90/field.c#L359). The inner loop starts at 3 and advances by 2. At most 13 increments suffice because `29² > 739`. The outer loop needs at most 369 candidates. Lean proves the two evaluators satisfy these loop relations, that the results are unique, and that appending each final prime produces exactly the corresponding [certified list](../fields/Certificates.lean) in order.
2. [ListedProducts.lean](ListedProducts.lean) converts each existing elementary prime certificate to Mathlib's `Nat.Prime`. The index map is injective. For the full list product Q the checker derives `p+1 = 4Q`, squarefreeness and positivity. Each listed prime is odd, divides `p+1` and is coprime to p. Every selected product divides Q and is squarefree. For a nonempty selection a prime divides the product, so it exceeds 1. It is at most Q, hence strictly less than p. The separate [field primality certificates](../fields/README.md) are unnecessary for these integer inequalities.
3. [IdealLaws.lean](IdealLaws.lean) computes the determinant of multiplication by `x + y√(−p)` in the basis `(1, √(−p))`. The determinant equals `x² + p y²` and is nonnegative. A principal norm strictly below p forces `y = 0`, leaving the square of the natural absolute value of x. The negative direction's class and norm follow from the product relation between a split ideal and its conjugate.
4. [LowBits.lean](LowBits.lean) uses the signed exponent already defined in [Tapes.lean](../distributions/Tapes.lean). For a common upper vector, equal low bits contribute the identity ideal. A change contributes its direction or its conjugate. The product class equals the difference of the two full signed tape classes, and its norm is exactly the product over the changed positions. For a nonempty change this norm is squarefree and strictly between 1 and p, so its class cannot be trivial. Oriented freeness then gives injectivity. Folding retains at most two signs.
5. [ProfileSpread.lean](ProfileSpread.lean) instantiates the implications using the existing canonical ciphertext and finite sampling model. It uses the one-sender Chord layout and salt length for each label.

## Explicit mathematical boundary

The Lean parameters model a commutative monoid J of nonzero invertible integral ideals, an additive class group Γ and the [Chord action](../formal/Chord.lean). The hypotheses in `IdealModel.Laws`, `Directions` and the profile theorem are as follows.

* The class and natural norm maps preserve products and identities. In the additive class group a product corresponds to a sum.
* A class is zero exactly when the ideal has a generator with integer coordinates in the stated order. For a generated ideal its norm is the absolute determinant of multiplication by that generator.
* The direct ideal for coordinate i has norm equal to the corresponding listed prime. Its product with the conjugate ideal is generated by that rational prime.
* The oriented coefficient map `X.A` is injective on the supplied class group. This freeness hypothesis applies before folding.

The tape class is defined by summing each signed exponent times the direct ideal class. No low-bit injectivity, principal small-norm contradiction or spread estimate is assumed in that definition. Concrete ideal arithmetic, the identification of the relevant endomorphism order, the split ideals and the free oriented action still require justification for the intended instantiation. The loop theorems use natural-number semantics and a transcription of the public setup. They do not prove source or compiler refinement. No statement here establishes constant-time behavior, memory safety, action completion, a computational assumption or the external security reductions.

## Replay

Run `sh check.sh` here with Lean 4.19.0 and the dependencies pinned by [the formal project](../formal/lake-manifest.json). The script builds the required Mathlib modules, recompiles all local dependencies in a temporary directory, and checks all five modules with warnings treated as errors. A first run can require network access.

[CHECKS.txt](CHECKS.txt) includes the dependency report for every local theorem and lemma as well as the imported local checks. The reports use only Lean's standard propositional extensionality, quotient soundness and classical choice, or no axioms. The algebraic premises remain explicit arguments to the theorems.
