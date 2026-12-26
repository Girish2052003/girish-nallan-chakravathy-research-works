# Round 18 verification record

26 December 2026. CPython 3.12.16 on Linux x86-64. All files needed to reproduce these checks are in this directory.

## End-to-end exchanges

Each profile completed a fresh exchange using operating-system randomness. The session keys agreed. Each run then added one modulo $p$ to the ciphertext body without changing the length or header. The new ciphertext gave explicit rejection. The table gives wall-clock seconds from one run of each profile, with several processes running concurrently. These are observations, with no statistical performance claim.

| Label | Key generation | Encapsulation | Decapsulation | Reject changed body | Public / private / ciphertext / shared bytes |
|---:|---:|---:|---:|---:|---|
| 128 | 1.846 | 9.278 | 10.209 | 11.230 | 130 / 75 / 259 / 32 |
| 192 | 5.438 | 29.324 | 32.999 | 34.895 | 194 / 104 / 388 / 32 |
| 256 | 14.615 | 71.755 | 89.213 | 87.488 | 258 / 131 / 515 / 32 |

The fixed examples also passed generation, a separate replay including decapsulation and changed-body rejection, and the alternative formula check. Each JSON example contains a deliberately public tape, message, encoded keys, ciphertext and shared key. No fresh private or session keys from the timing runs were saved.

| Public example | SHA-256 of JSON bytes, UTF-8 with LF |
|---|---|
| [128](vector_128.json) | `6aaa9d7dee3811ed3200c9507fbe726324f91d784b711e7e093ade351b4dfbd3` |
| [192](vector_192.json) | `5fe5f9323ddc182d9e1fc34444c8844b51352d51e0d7d3d049b0fd7a71236f43` |
| [256](vector_256.json) | `cf48858cede5cef7f4d7673b2ce6e7b8b9a64b0965e18d359d7506e902ddd2a9` |

## What was checked

The original 15 unit tests and the added standalone ladder test passed (16 total). The full-size computations above are additional checks.

* [Small affine reference](test_small_action.py). Direct point counting checked all 419 coefficients and found 27 valid ones. For each of these, both signs of all three prime degrees were computed with affine Vélu sums. The projective implementation agreed with the reference on 783 actions, including mixed signs and repeated prime steps.
* [Counting checks](test_counting.py). Enumerated useful abscissas for all 162 combinations of coefficient, sign and degree in the small model. Checked all 512 high-bit prefixes with all eight low-bit choices. Compared the affine method and both projective quotient formulas on 343 additional vectors starting at the base.
* [Cycle tests](test_cycle.py). Checked 6,561 formal arrays over the ternary field. Explicit row and column switches and the nine coefficients each classified the arrays into the same 1,377 orbits. The independent count from Burnside's formula is $(3^8+6\cdot3^6+3^4)/8=1377$. The ternary field here is a finite test fixture only. Tests also cover all lift choices in the worked example, degenerate sender tapes, recipient retries, malformed lengths, out-of-range values, wrong keys and comparison to full re-encryption. The profile checks verify all three prime certificates, the serialization lengths and the published header and key hash inputs.
* [Full-size alternate computation](check_vectors.py). Rebuilt every published field of all three examples from the test seed. The second program uses direct sums and differences of the known vectors, a different isogeny formula, different batch sizes and a separate transcript implementation. The first version shared the project's point functions. The standalone version now implements its own projective operations and imports only the standard library. The checker and KEM still use Python's SHAKE256 implementation and the same mathematical specification.

## Standalone verification on 26 December 2026

A repeat using the unchanged KEM and fixture bytes from [f64eb49c](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/f64eb49c4ae8bc3c43e2cb609a5af4aecd4042e9) completed one fresh exchange and one deterministic replay per profile. All six exchanges agreed, matched the byte counts above and rejected the changed body. The three JSON digests also matched the table. The new checker ran in isolated Python mode with site initialization disabled and reproduced all six fields of each published fixture, including the complete ciphertext and shared key. This checks interoperability on published examples. It does not provide an independent security evaluation.

### Standalone ladder check

The checker can run with only its source file and the public JSON fixtures. It uses [direct coordinate formulas](ARITHMETIC.md#point-arithmetic-in-the-standalone-checker) and starts its ladder at infinity. This addresses a gap in the original comparison, where the KEM and vector verifier could agree because both called the same point code.

The small-field test checks all 419 abscissas for each of 27 valid coefficients. It chooses one affine lift on the curve or its twist, since opposite lifts have the same abscissa after multiplication. For each lift the test compares 15 scalar multiples against repeated affine addition, including zero, the group order and the adjacent scalars. All **169,695 comparisons** agreed. The check rejects an invalid projective pair even when the expected result is infinity.

## Reproduce from the repository root

```sh
python3 -m unittest discover -s research-isogenies/round18 -v
python3 research-isogenies/round18/demo.py --sizes
python3 research-isogenies/round18/demo.py
python3 research-isogenies/round18/demo.py --vectors
python3 -I -S research-isogenies/round18/check_vectors.py
```

Running the full sequence serially can take several minutes. Supply one label to either program to limit it to that profile. The unit tests alone do not recompute the expensive full-size actions. The last three commands do.

These tests concern honest functionality and the specified rejection cases. The written proofs have not been machine-checked. No external review, concrete security rating, side-channel certification or claim of global originality follows from the checks.
