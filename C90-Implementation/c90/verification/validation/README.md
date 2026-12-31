# Public order validation

Run `sh check.sh` with the Lean 4.19.0 toolchain and the [pinned Mathlib project](../../../assurance/formal/README.md). [The clean replay](CHECKS.txt) checks 41 local theorem dependency reports as well as the imported arithmetic results. All ten modules compile in a fresh directory with warnings as errors.

## Main result

[`profile_order`](CoordinatesScan.lean) is an equivalence for a mathematical transcription of the order test in [`ch_valid`](../../action.c). For each prime list in `ready`, put `p = 4 ∏ q − 1`. Assume finite commutative groups for a curve and its twist, the order sum `2(p + 1)`, Hasse's bound on the curve, and the coordinate facts in `Geometry`. The modeled test accepts exactly when both groups have order `p + 1`.

The geometry contract maps a group element to a coordinate below `p`. Points at excluded coordinates must be killed by four. For every other curve point, the selected representative at its coordinate must agree with it up to sign. A curve-only representative can be encoded as `(x,0)` and a twist-only one as `(0,y)`. Arithmetic on these pairs is componentwise. The proof uses the curve projection for completeness and both projections for soundness.

## Proof structure

1. [Order](Order.lean) tracks the cofactor through both recursive children. A successful leaf exhibits a nonzero point killed by its prime. The order sum carries divisibility across the two groups. The product of distinct witnessed primes divides the curve order and `p+1`. Its square strictly exceeds `4p` at acceptance. The Hasse gap is smaller than this common divisor and therefore zero.
2. [Collector](Collector.lean) checks abstract routes and links the [limb comparison](../limbs/Comparison.lean) to the strict threshold. The accumulator and modulus must encode the intended integers. The spare capacity for `4p` is checked at both limb widths. [Existence](Existence.lean) derives abstract witness existence by Cauchy's theorem.
3. [Traversal](Traversal.lean) uses the floor-half split, visits the right subtree first and prunes the identity. Membership in the resulting leaf list has the same condition as multiplying by every other remaining degree. [Coverage](Coverage.lean) shows that the cofactor for previously recorded degrees compensates exactly for removing them from the next tree.
4. [Enumeration](Enumeration.lean) uses Cauchy's theorem and coprimality with the omitted product to show that some representative detects each prime. [Mixed](Mixed.lean) combines the curve and twist. [Events](Events.lean) proves that no degree is emitted twice and that the emitted list is a permutation of the final marks in table order.
5. [Stopping](Stopping.lean) cuts the point list before the first failed order check and halts on the first successful leaf whose updated product passes the bound. It proves that this early decision agrees with the full product on the admissible prefix. [CoordinatesScan](CoordinatesScan.lean) derives the exact list from incrementing the integer coordinate modulo `p`, beginning at two and stopping at zero. It instantiates the shape, positivity, primality of the listed factors, capacity and limb-width conditions.

## Remaining correspondence

The proof concerns the order loop after the input range and discriminant tests. Its groups, scalar operations and point selection have mathematical semantics. Applying it to the whole C validator requires proving the coordinate and group facts for the actual curve family, correct Montgomery conversions and successive additions, correctness and success of scalar multiplication, the correspondence of the projective zero tests, and exclusion of all exceptional arithmetic failures for admissible inputs. The modeled list is finite and can be astronomically long. The result gives no practical time bound.

The C object checks on the validator and its index loop use separate memory and call contracts. The connection to this mathematical model, including the correspondence of initialized array prefixes and every helper call, remains a separate proof obligation. No timing or confidentiality conclusion follows from the order test.
