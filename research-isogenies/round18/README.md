# Round 18 · A compact KEM from a cycle of four isogeny differences

**Research candidate only. Do not use for real secrets.** All three profiles run from key generation to decapsulation. The mathematical construction gives exact agreement. The IND-CPA and IND-CCA results depend on an unverified prediction assumption and ideal hashes. There is no established security rating for any profile.

Round 17 used a ternary decoder and had a 7,088,151,760-byte public key at its middle target. This separate experiment uses a CSIDH-style isogeny class group action. It changes the security assumption. The size comparison does not imply equal security.

| Research label | Public key | Private key | Ciphertext | Shared key |
|---:|---:|---:|---:|---:|
| 128 | 130 B | 75 B | 259 B | 32 B |
| 192 | 194 B | 104 B | 388 B | 32 B |
| 256 | 258 B | 131 B | 515 B | 32 B |

These counts come from serialized full-size exchanges. Both parties must know which profile is in use. The private key stores the two exponent vectors and regenerates the public key when needed. The compact wire format costs time. One fresh 192 exchange took about 68 seconds in the variable-time Python reference.

## Separate candidate · Chord v1

[SG-DIFRA Chord](CHORD.md) uses one public coefficient per party and an ordered pair of folded field values. Its 192 profile measured 97 public-key bytes, 52 private-key bytes and 374 ciphertext bytes. [The proof](CHORD_PROOFS.md) gives a private inverse and conditional IND-CPA and IND-CCA bounds for a different prediction problem. [All three profiles ran end to end](CHORD_VERIFICATION.md). Chord has its own formats and test vectors. The remaining instructions on this page refer to Cycle.

## How both sides get the same answer

The recipient keeps two private actions and publishes two curve coefficients. The sender does the same with a fresh pair. Each public coefficient loses its sign. Both people can use their own actions to fill a two-by-two table of number pairs. They may disagree about the order of the numbers in a whole row or column.

Adding and multiplying the two numbers in each cell removes the order. The construction also multiplies the four differences around the rectangle. Switching a whole row or column changes two signs, which cancel. These nine numbers form a polynomial. Evaluating it at a public challenge gives the common field element. The sender adds it to a random message and the receiver subtracts it. A re-encryption check binds the received data to that message before the receiver returns a session key.

The [mathematical question](PROBLEM.md) asks someone given only the public pairs and challenge to predict the exact field element. **Proving both parties agree does not prove that an outsider cannot predict it.** The [security argument](SECURITY.md) explains exactly how that missing premise enters the two KEM guarantees.

## Try it

Run from the root of the repository with Python 3.10 or later. No third-party packages are needed.

```sh
python3 research-isogenies/round18/demo.py --sizes
python3 research-isogenies/round18/demo.py 128
```

The second command generates fresh keys, checks agreement and modifies a correctly encoded ciphertext body to check rejection. It reports four times in seconds for key generation, encapsulation, successful decapsulation and the rejection check. It prints no secrets. Use `192` or `256` to change profiles. Omitting the label runs all three.

```sh
python3 -m unittest discover -s research-isogenies/round18 -v
python3 research-isogenies/round18/demo.py --vectors
python3 -I -S research-isogenies/round18/check_vectors.py
python3 -I -S research-isogenies/round18/check_primes.py
```

The first command runs finite checks. The second replays the examples through the KEM. The third rebuilds every published field using a standalone implementation with only the Python standard library. The fourth verifies all three field primes using a second witness and prints fingerprints of the moduli. The flags isolate the checkers from the project import path and site packages. Both full-size checks can take several minutes. See the [verification record](VERIFICATION.md) for what they establish.

## Read the work

| Question | File |
|---|---|
| What exactly is the proposed problem and why do signs cancel? | [Definition, example and proofs](PROBLEM.md) |
| What does each byte mean? | [Protocol specification](SPEC.md) |
| Do Python and JavaScript read the examples the same way? | [Serialization checks](VERIFICATION.md#serialization-and-hash-inputs-on-26-december-2026) |
| Where do the security implications stop? | [Conditional ROM and QROM results](SECURITY.md) |
| Why are the moduli prime and the accepted curves valid? | [Arithmetic and circuit argument](ARITHMETIC.md) |
| Which ideas appeared previously? | [Prior work and limits of the originality claim](RELATED.md) |
| How can I reproduce the evidence? | [Verification record](VERIFICATION.md) |
| Where is the code? | [KEM](cycle_kem.py) · [Action](action.py) · [Example](demo.py) · [Second calculation](check_vectors.py) |

This directory contains an independent line of research. [Round 17](../../research-2028/round17/README.md) and the historical manuscripts remain available unchanged.
