# Field primality in Lean 4

This package proves primality of the three exact Round 18 Chord moduli. It uses Lean 4.19.0 and its standard library. Run `sh check.sh` here to check the source in a fresh temporary build directory. The script treats all warnings as errors and prints the logical dependencies of the main declarations. See [CHECKS.txt](CHECKS.txt) for the recorded replay.

## Results

[Certificates.lean](Certificates.lean) defines the lists of odd primes in the profiles and the integer `modulus qs = 4 * product(qs) - 1`. Its predicate `Prime n` asserts that `n ≥ 2` and every natural-number divisor of `n` equals either 1 or `n`. The conversion to Mathlib's `Nat.Prime` is exactly `Nat.prime_def.mpr`.

| Lean theorem | Claim | Number of factors in the order witness |
| --- | --- | ---: |
| `Chord.OrderCheck.p128` | `Prime (modulus factors128)` | 32 |
| `Chord.OrderCheck.p192` | `Prime (modulus factors192)` | 45 |
| `Chord.OrderCheck.p256` | `Prime (modulus factors256)` | 57 |

The theorems have no field-primality hypothesis. The reported dependencies are Lean's standard propositional extensionality, classical choice and quotient soundness. The code uses kernel reduction for certificate evaluation.

## Why the certificates work

For the proposed modulus `N`, a witness consists of a pair `z` and a tree of small primes with product `M`. Multiplication on pairs represents multiplication of complex integers with `i² = -1`. The value `N - 1` represents −1 in arithmetic modulo `N`.

1. [OrderCheck.lean](OrderCheck.lean) checks that `N > 1`, that the square of the represented −1 is 1, and that `M² > 4N`. It checks that the witness times its conjugate is 1 and that `z^M = 1`. At each prime leaf `q` it checks that the second coordinate of `z^(M/q)` is coprime to `N`. These cofactor powers are computed recursively by raising each subtree's input to the product of the opposite subtree.
2. Suppose a prime `p` divides `N`. [Plane.lean](Plane.lean) proves that reducing the multiplication modulo `p` preserves the pair operations and the norm-one equation. [Sound.lean](Sound.lean) proves correctness of the bounded exponentiation and cofactor computations. Each coprimality check forces a nonzero second coordinate modulo `p` and therefore excludes the identity.
3. [Cyclic.lean](Cyclic.lean) proves that the least positive period is exactly `M`. Any proper divisor period would also make `M/q` a period for some prime factor `q` of `M`. Consequently the first `M` powers are distinct.
4. [Bound.lean](Bound.lean) proves that there are at most `2p` norm-one pairs. Equal first coordinates give equal squares of the second coordinates. Over a prime modulus the latter must be equal or opposite, so a single additional bit suffices to label them uniquely. A finite counting argument yields `M ≤ 2p`.
5. If `N` were composite it would have a prime divisor with `p² ≤ N`. The resulting inequality `M² ≤ 4N` contradicts the checked bound. [Sound.lean](Sound.lean) packages the full implication as `Chord.OrderCheck.sound`.

[FieldCertificates.lean](FieldCertificates.lean) supplies the three witness pairs and trees. These data were obtained from the Round 18 witness `(3/5, 4/5)` modulo `N`. Starting with the largest profile factors, keep each `q` for which the second coordinate of `g^((N+1)/q)` is coprime to `N`. Stop at `M² > 4N` and use `z = g^((N+1)/M)`. The checker verifies the final data directly, so the search procedure and any software used to obtain them lie outside the trusted proof.

These certificates establish primality and the associated modular arithmetic facts. They make no claim about the security of the KEM, the curve action implementation or side-channel behavior.
