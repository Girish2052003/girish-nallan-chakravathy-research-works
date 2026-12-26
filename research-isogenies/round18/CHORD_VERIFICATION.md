# Chord v1 verification record

26 December 2026. CPython 3.12.16 on Linux. [Specification](CHORD.md) · [Proofs and assumptions](CHORD_PROOFS.md). The base revision was [e0e32f8](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/e0e32f846287a13f182e98082139a7fdd7343985). Chord reuses the existing arithmetic and prime lists. The Cycle implementation and fixtures are unchanged.

## Full-size exchanges

Each profile completed a fresh exchange using operating-system randomness, then a separate deterministic replay. Each replay included re-encryption during decapsulation and a second decapsulation with the lowest salt bit toggled. All six key comparisons agreed. All three changed salts gave explicit rejection. The body and sender coefficient remain unchanged in this check. Thus the recovered message forces the original salt and rejection follows even if two different messages could otherwise give the same header.

| Profile | Measured public / private / ciphertext / shared bytes | Fresh exchange, seconds | Replay including rejection, seconds | Alternate computation |
|---:|---|---:|---:|---|
| 128 | 65 / 38 / 250 / 32 | 9.861 | 17.250 | Matched |
| 192 | 97 / 52 / 374 / 32 | 28.138 | 44.075 | Matched |
| 256 | 129 / 66 / 498 / 32 | 78.228 | 104.710 | Matched |

Individual runs overlapped. These wall-clock times are observations from one run of each kind per profile. No fresh private or session key was saved.

## Public examples

All key and message material in these examples is deliberately public. Never use it to protect data. The digest covers the UTF-8 JSON file including the final LF.

| Example | SHA-256 |
|---|---|
| [128](chord_128.json) | `9b009c73cafc84eb015f250c38425c741413458f83aa8712d0e5e7f28d3d4b6e` |
| [192](chord_192.json) | `f36a3e810616b4339e562f214168d30a35143417462e329980d8cce23f773ac6` |
| [256](chord_256.json) | `619a8a19ae23a7291299b073b77411684f5b30a44f71bc6dbd69bd9c96ab3055` |

For each profile, apply SHAKE256 to ASCII `public-test-only/` followed by the [Chord domain](CHORD.md#hash-inputs). Read $W(16^n)+W(B^2)$ bytes. Interpret the first $W(16^n)$ bytes as an unsigned big-endian integer modulo $16^n$ for the recipient tape. Interpret the rest as an integer modulo $B^2$ for the message. This reduction is only a way to define the examples. Fresh messages use exact uniform sampling. The label is a JSON integer. The other five fields are fixed-width lowercase hexadecimal strings without a prefix.

[check_chord.py](check_chord.py) derives all six fields from the profile and public seed. It imports the [sieve](check_primes.py) and [alternate Montgomery arithmetic](check_vectors.py) but neither KEM implementation. It computes the endpoints directly on the known sum and difference vectors, halves by first taking an even representative and assembles the ciphertext by powers of the radix. The KEM uses private actions on the two lifts, multiplies by the inverse of two and packs by successive multiply-adds. Both computations use Python's SHAKE256 and the same specification. This is implementation cross-checking within one project.

## Finite evidence

All ten [Chord tests](test_chord.py) and all 42 tests in the combined Round 18 suite passed. The independent certificate checker also verified the three field moduli.

* At $p=419$ the 175,561 formal ordered pairs gave 44,100 distinct labels. One label had a single preimage, 418 had two and 43,681 had four. Each label matched exactly one orbit under swap and common negation.
* The linear classification held over the three fields with 3, 5 and 7 elements. The test compares swap invariance on every input against the predicted invertible row pairs.
* For 702 pairs of small vectors drawn from the three-coordinate grid with entries in $\{-1,0,1\}$ and a nonzero recipient, both parties and both peer lifts agreed with the independent [affine Vélu calculation](test_small_action.py). This gives 2,808 comparisons. The sender set includes zero.
* Three masks, including zero and the maximum coordinate pair, each permuted all 44,100 messages with exact recovery. Further checks cover resampling, the worked example, identity senders, salt binding, malformed encodings, field validation and the ordering of the two coordinates.
* For every full profile the tests checked widths, the live parameters against the sieve, all 16 corners of the four packed components, unused hash bits and the published transcript. Full-size action replays are separate from the unit tests.

## Reproduce from the repository root

Use Python 3.10 or later. No third-party packages are needed.

```sh
python3 -m unittest discover -s research-isogenies/round18 -p 'test_chord.py' -v
python3 -I -S research-isogenies/round18/check_primes.py
python3 research-isogenies/round18/chord_demo.py --sizes
python3 research-isogenies/round18/chord_demo.py
python3 research-isogenies/round18/chord_demo.py --vectors
python3 -I -S research-isogenies/round18/check_chord.py
```

Append a label to either Chord script to select one profile. The last three commands can take several minutes. The alternate checker needs its two sibling arithmetic files. For all Round 18 unit tests, omit the filename filter from the first command.

These results concern functionality and reproducibility. The proofs are written arguments. No proof assistant, independent external review, practical security rating or constant-time certification is claimed.
