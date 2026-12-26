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

All 32 tests in the Cycle revision passed, including the constant-output test below. The [separate Chord record](CHORD_VERIFICATION.md) covers the additional tests and combined suite. The full-size computations above are additional checks.

* [Small affine reference](test_small_action.py). Direct point counting checked all 419 coefficients and found 27 valid ones. For each of these, both signs of all three prime degrees were computed with affine Vélu sums. The projective implementation agreed with the reference on 783 actions, including mixed signs and repeated prime steps.
* [Counting checks](test_counting.py). Enumerated useful abscissas for all 162 combinations of coefficient, sign and degree in the small model. Checked all 512 high-bit prefixes with all eight low-bit choices. Compared the affine method and both projective quotient formulas on 343 additional vectors starting at the base.
* [Cycle tests](test_cycle.py). Checked 6,561 formal arrays over the ternary field. Explicit row and column switches and the nine coefficients each classified the arrays into the same 1,377 orbits. The independent count from Burnside's formula is $(3^8+6\cdot3^6+3^4)/8=1377$. The ternary field here is a finite test fixture only. Tests also cover all lift choices in the worked example, degenerate sender tapes, recipient retries, malformed lengths, out-of-range values, wrong keys and comparison to full re-encryption. The profile checks verify all three prime certificates, the serialization lengths and the published header and key hash inputs.
* [Full-size alternate computation](check_vectors.py). Rebuilt every published field of all three examples from the test seed. The second program uses direct sums and differences of the known vectors, a different isogeny formula, different batch sizes and a separate transcript implementation. The first version shared the project's point functions. The standalone version now implements its own projective operations and imports only the standard library. The checker and KEM still use Python's SHAKE256 implementation and the same mathematical specification.

## Standalone verification on 26 December 2026

A repeat using the unchanged KEM and fixture bytes from [f64eb49c](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/f64eb49c4ae8bc3c43e2cb609a5af4aecd4042e9) completed one fresh exchange and one deterministic replay per profile. All six exchanges agreed, matched the byte counts above and rejected the changed body. The three JSON digests also matched the table. The new checker ran in isolated Python mode with site initialization disabled and reproduced all six fields of each published fixture, including the complete ciphertext and shared key. This checks interoperability on published examples. It does not provide an independent security evaluation.

### Standalone ladder check

The checker can run with only its source file and the public JSON fixtures. It uses [direct coordinate formulas](ARITHMETIC.md#point-arithmetic-in-the-standalone-checker) and starts its ladder at infinity. This addresses a gap in the original comparison, where the KEM and vector verifier could agree because both called the same point code.

The small-field test checks all 419 abscissas for each of 27 valid coefficients. It chooses one affine lift on the curve or its twist, since opposite lifts have the same abscissa after multiplication. For each lift the test compares 15 scalar multiples against repeated affine addition, including zero, the group order and the adjacent scalars. All **169,695 comparisons** agreed. The check rejects an invalid projective pair even when the expected result is infinity.

## Second primality certificate on 26 December 2026

The [standalone checker](check_primes.py) proved all three field moduli prime with a [second witness](ARITHMETIC.md#a-second-witness-using-pairs-of-integers). It reconstructs the factors independently and checks the order bound using arithmetic on pairs of integers. Both proofs use the same divisor bound. The digest column identifies the exact modulus by SHA-256 of its shortest unsigned big-endian byte string.

| Profile | Counted primes | Bits in their product | Modulus digest |
|---:|---:|---:|---|
| 128 | 74 of 75 | 516 | `ffd1a013161b6a407b4054dd139afdff3ba2aad2f84971951ea29b12af0f6bc9` |
| 192 | 101 of 104 | 762 | `7bf07cd1fa77c06f290e87000e5ca86b7e01b364cbea0aefdd4b64343a806aee` |
| 256 | 130 of 131 | 1022 | `b91d782844ab48d8df2299680ee46e5112e83ca3ca2c6aab2fa87a1812e43f1b` |

The [four added tests](test_primes.py) compare the actual KEM parameters and all 310 cofactor traces. They also check malformed lists, a composite modulus and a prime for which the new witness gives insufficient evidence. Across 286 small products, every acceptance by either verifier agreed with trial division. At that stage all 20 Round 18 unit tests passed. These checks certify the field primes only. The profile labels remain research targets.

## Signed orbits and polynomial identities on 26 December 2026

The [three new tests](test_orbits.py) passed. The suite had 23 passing tests at that stage. The table counts connected components under the four individual row and column flips. Here $k$ is the number of cells containing unequal values.

| Field size | Arrays | $k=0$ | $k=1$ | $k=2$ | $k=3$ | $k=4$ | Total orbits |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 3 | 6,561 | 81 | 324 | 486 | 324 | 162 | 1,377 |
| 5 | 390,625 | 625 | 5,000 | 15,000 | 20,000 | 20,000 | 60,625 |

Every array belonged to exactly one visited component. Every component had the predicted size, shared one coefficient tuple and had a different tuple from every other component in its field. These counts concern all formal arrays. They do not describe the distribution of generated curves.

Each of the three profile fields also passed 2,304 comparisons of direct polynomial evaluation with the KEM's coefficient construction and evaluation, plus 6,561 checks of the discriminant identity. The [grid argument and its degree assumptions](PROBLEM.md#finite-grids-over-the-three-profile-fields) explain the scope of these checks.

To repeat just these checks from the repository root, run `python3 -m unittest discover -s research-isogenies/round18 -p 'test_orbits.py' -v`.

## Serialization and hash inputs on 26 December 2026

The [Python tests](test_wire.py) compared both roles of the pair decoder against a list built by direct point counts and lexicographic enumeration at $p=419$. All 65,536 two-byte strings were checked in each role, including re-encoding every accepted pair. The 14 valid sign representatives gave 196 sender pairs and 156 recipient pairs. Only recipients require two distinct nonzero entries.

Across the three full profiles, each tape position round-tripped all 256 byte values, giving 79,360 position checks. The tests also covered pair and field boundaries, every strict prefix of each example ciphertext and one appended zero byte per example.

The [standalone JavaScript checker](check_wire.mjs) rebuilt the field widths, public test tapes and messages. It unpacked and re-encoded the ordered pairs, checked ranges and recipient restrictions, and reproduced the SHAKE256 challenge and shared key. Python and Node.js 24.24.0 agreed on the [decoded transcript](SPEC.md#decoded-transcript-for-interoperability-tests) digests for all three examples. Transcript lengths were 853, 1,232 and 1,589 bytes respectively. JavaScript does no curve membership checks, action computation or decapsulation. The runtimes may share a cryptographic library.

To repeat these checks from the repository root, run the following commands. The second uses only built-in Node.js modules and is optional for Python users.

```sh
python3 -m unittest discover -s research-isogenies/round18 -p 'test_wire.py' -v
node research-isogenies/round18/check_wire.mjs
```

## Honest agreement over the small message space on 26 December 2026

The [agreement test](test_agreement.py) fixes the [worked recipient](PROBLEM.md#the-same-message-with-the-kem-hash-inputs) at $p=419$. It supplies each of four public example tapes to key generation, changing the signs of the two recipient vectors independently. All four gave the same ordered public key. It then supplies each message from 0 through 418 to the encapsulation API. The KEM retains its usual SHAKE256 computations and random curve point choices.

An independent calculation uses the known vectors, [affine Vélu sums](test_small_action.py), direct powers and separate byte packing. It shares Python's SHAKE256 implementation with the KEM. All 419 ciphertexts and shared keys agreed byte for byte. All **1,676 decapsulations** across the four sign choices returned the expected key. The 419 cases included 204 modular wraps in the body addition, 28 sender pairs containing zero and 36 with equal entries.

For reproduction, concatenate the 419 records in increasing message order. Each record contains the two-byte unsigned big-endian message, five-byte ciphertext and 32-byte shared key. The SHA-256 digest of these 16,341 bytes is `5f40f478338ba2eed0ac0dfd33679a711ea8d17e8e917c5eaec06227c867a390`. The coverage is exhaustive only over messages and these four sign choices for one small recipient.

From the repository root, run `python3 -m unittest discover -s research-isogenies/round18 -p 'test_agreement.py' -v`.

## Public encryption circuit lemma on 26 December 2026

The [advice tests](test_advice.py) verified the integer useful-point counts and the one-third lower bound for all 310 listed prime positions. They checked both sides of the [length threshold](ARITHMETIC.md#exact-lengths-for-the-advice-list) for each profile. Under the stated counting hypotheses, lists of 901, 1,341 and 1,774 entries respectively suffice for the existence argument.

For the small field only, a single 12-entry list covered all 162 coefficient, sign and degree combinations. The first useful entry in each scan agreed with affine point enumeration and repeated addition. Every selected quotient agreed with the affine Vélu calculation. Reusing these checked transitions, the eight-slot model matched all 1,296 combinations of starting coefficient, prime and signed exponent. This check constructs no full-size advice and implements no quantum circuit. The [conditional proof](SECURITY.md) still requires its nonuniform resource qualification when using this lemma.

From the repository root, run `python3 -m unittest discover -s research-isogenies/round18 -p 'test_advice.py' -v`.

## Transform hypotheses and constants on 26 December 2026

The [source comparison](SECURITY.md#checking-the-reduction-against-the-source) records the definitions, advantage conventions and OW-CPA branches used from Hövelmanns, Hülsing and Majenz, arXiv:2203.10182v1. Both displayed bounds matched the cited corollaries after setting the failure term to zero. A [separate argument](SECURITY.md#no-direct-queries-to-the-key-oracle) covers the case of no direct key-oracle queries in the stated single-recipient ideal model.

The [constant-output test](test_agreement.py) supplied the same sender tape and challenge for all 419 messages of the small worked recipient. It also returned the same 32-byte key every time. All ciphertexts shared one header and had distinct bodies. Both encapsulation and decapsulation called the coin and key functions with the expected message, public key and output lengths in every case. This checks message recovery even when the key bytes cannot distinguish messages. The test substitutes both functions deliberately. It does not model quantum queries or establish the prediction premise.

From the repository root, run `python3 -m unittest discover -s research-isogenies/round18 -p 'test_agreement.py' -v`.

## Reproduce from the repository root

```sh
python3 -m unittest discover -s research-isogenies/round18 -v
python3 -I -S research-isogenies/round18/check_primes.py
python3 research-isogenies/round18/demo.py --sizes
python3 research-isogenies/round18/demo.py
python3 research-isogenies/round18/demo.py --vectors
python3 -I -S research-isogenies/round18/check_vectors.py
```

Running the full sequence serially can take several minutes. Supply one label to the demo or vector checker to limit it to that profile. The unit tests alone do not recompute the expensive full-size actions. The last three commands do.

These tests concern honest functionality and the specified rejection cases. The written proofs have not been machine-checked. No external review, concrete security rating, side-channel certification or claim of global originality follows from the checks.
