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

A second run at [7dc6f28](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/7dc6f28f674d919ec9c3207e80f306240965530b) reproduced all three fresh exchanges and all three public replays, including salt rejection and the byte counts above. The alternate computation matched every fixture again, the three file digests were unchanged and all ten focused Chord tests passed. The timing table retains the original measurements.

## Public examples

All key and message material in these examples is deliberately public. Never use it to protect data. The digest covers the UTF-8 JSON file including the final LF.

| Example | SHA-256 |
|---|---|
| [128](chord_128.json) | `9b009c73cafc84eb015f250c38425c741413458f83aa8712d0e5e7f28d3d4b6e` |
| [192](chord_192.json) | `f36a3e810616b4339e562f214168d30a35143417462e329980d8cce23f773ac6` |
| [256](chord_256.json) | `619a8a19ae23a7291299b073b77411684f5b30a44f71bc6dbd69bd9c96ab3055` |

For each profile, apply SHAKE256 to ASCII `public-test-only/` followed by the [Chord domain](CHORD.md#hash-inputs). Read $W(16^n)+W(B^2)$ bytes. Interpret the first $W(16^n)$ bytes as an unsigned big-endian integer modulo $16^n$ for the recipient tape. Interpret the rest as an integer modulo $B^2$ for the message. This reduction is only a way to define the examples. Fresh messages use exact uniform sampling. The label is a JSON integer. The other five fields are fixed-width lowercase hexadecimal strings without a prefix.

[check_chord.py](check_chord.py) derives all six fields from the profile and public seed. It imports the [sieve](check_primes.py) and [alternate Montgomery arithmetic](check_vectors.py) but neither KEM implementation. It computes the endpoints directly on the known sum and difference vectors, halves by first taking an even representative and assembles the ciphertext by powers of the radix. The KEM uses private actions on the two lifts, multiplies by the inverse of two and packs by successive multiply-adds. Both computations use Python's SHAKE256 and the same specification. This is implementation cross-checking within one project.

## Cross-language wire verification

The [public action records](chord_endpoints.json) let a second implementation check the full Chord wire format without implementing curve arithmetic. They contain only data derived from the three public test seeds. Never collect these values from live exchanges. The file's SHA-256 is `b51706cb4d236f1d5c032ca25769cf524be858830078587c652cafb14daf4610`.

Each profile has six lowercase hex strings. The first two, `a` and `b`, store the recipient and sender vectors in prime order, one signed two's-complement byte per exponent. The other four, `recipient`, `sender`, `sum` and `difference`, store $A(a)$, $A(b)$, $A(a+b)$ and $A(a-b)$ **before folding**, in $W(p)$ unsigned big-endian bytes each. For profile 192, an unfolded value takes 98 bytes while its folded public encoding takes 97.

The [Python checker](check_chord.py) recomputes these records from scratch and compares them with the file. The [Node.js checker](check_chord_wire.mjs) independently derives the prime products, widths, public sample messages, signed tapes and salts. It uses the four recorded action results to reconstruct the complete public vectors. For each reduced sum or difference $z$, exactly one of $z,p-z$ is even. Its ordinary half lies in $[0,(p-1)/2]$ and represents one sign of the modular half. This gives the folded coordinate directly. The checker also unpacks each stored ciphertext by successive divisions, subtracts the two mask digits separately and checks the recovered message bytes.

Run both checks from the repository root. The JavaScript check uses only built-in Node.js modules.

```sh
python3 -I -S research-isogenies/round18/check_chord.py
node research-isogenies/round18/check_chord_wire.mjs
```

On 26 December 2026, CPython 3.12.16 regenerated all three sets of action inputs and outputs. Node.js 24.24.0 matched all six fields of each original fixture, including every ciphertext byte. The unchanged KEM from [6a68f55](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/6a68f556cad11a009ef35829b4a51309d1468c61) also repeated all three fresh exchanges and three public replays with the sizes above and rejected each changed salt. The ten focused Chord tests passed.

JavaScript relies on the recorded action results and does not check curve membership or perform private decapsulation. The runtimes may share a SHAKE256 backend.

## Finite evidence

The original ten [Chord tests](test_chord.py) passed as part of the 42-test Round 18 suite before the exhaustive check below was added. The independent certificate checker also verified the three field moduli.

* At $p=419$ the 175,561 formal ordered pairs gave 44,100 distinct labels. One label had a single preimage, 418 had two and 43,681 had four. Each label matched exactly one orbit under swap and common negation.
* The linear classification held over the three fields with 3, 5 and 7 elements. The test compares swap invariance on every input against the predicted invertible row pairs.
* For 702 pairs of small vectors drawn from the three-coordinate grid with entries in $\{-1,0,1\}$ and a nonzero recipient, both parties and both peer lifts agreed with the independent [affine Vélu calculation](test_small_action.py). This gives 2,808 comparisons. The sender set includes zero.
* Three masks, including zero and the maximum coordinate pair, each permuted all 44,100 messages with exact recovery. Further checks cover resampling, the worked example, identity senders, salt binding, malformed encodings, field validation and the ordering of the two coordinates.
* For every full profile the tests checked widths, the live parameters against the sieve, all 16 corners of the four packed components, unused hash bits and the published transcript. Full-size action replays are separate from the unit tests.

### Every message for the worked recipient

On 26 December 2026 all eleven focused Chord tests passed with the implementation at [b072c51](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/commit/b072c51f87974659b3f3590cb505ab3390ff81e8). Separate fresh exchanges again matched the three full-size byte counts. The alternate Python checker regenerated all three public vectors and action records, and the Node.js wire checker matched each vector.

The [exhaustive agreement test](test_chord_agreement.py) checks all 44,100 messages of the [worked example](CHORD.md#worked-example) at $p=419$. The tapes `0988` and `0788` represent opposite vectors and both generate the public byte `9e`. For each message the test derives the sender from SHAKE256 and evaluates the signed sum and difference directly using the [affine Vélu reference](test_small_action.py). It computes each expected ciphertext and key independently of the KEM's packing and mask functions.

All 44,100 encapsulations matched and produced distinct ciphertexts. Both tapes recovered the correct key in all 88,200 decapsulations. The test also checks the exact message bytes supplied to both hash calls, so agreement is checked before hashing as well. The sender coefficient was zero in 1,657 examples.

| Coordinates wrapping modulo 210 during addition | Messages |
|---|---:|
| Neither | 13,328 |
| First only | 7,949 |
| Second only | 11,324 |
| Both | 11,499 |

SHA-256 of the concatenated records in ascending message order was `13c0ac3669fa60d47fd00e1947b75b7dd2ac6b033bdc9dd5927c48cc592eb1ee`. Each record contains the two message bytes, four ciphertext bytes and 32 key bytes, without separators.

The test fixes the key and message draws and caches repeated calls to the test field's action and validation methods. First evaluations use the original methods. Both paths use Python's SHAKE256. Coverage is exhaustive for the messages of this one small public key under the specified hash functions. Other keys, arbitrary coin functions and full-size message spaces are outside this enumeration.

## Symbolic agreement checks

[chord_agreement.smt2](chord_agreement.smt2) uses unbounded integers with $h\ge 1$, $p=2h+1$ and $B=h+1$. The algebra here works for every odd modulus at least three. The model makes no claim that arbitrary odd moduli support the curve action. It checks each statement by asking whether its negation can hold under the listed constraints.

| Checks | Statement in the model |
|---|---|
| T1, T2 | Folding gives a digit and identifies exactly the two signs. Doubling a halved residue recovers it, and the sum and difference coordinates invert. |
| T3a, T3b | Two formal pairs have the same ordered label exactly when related by swap and common negation. Every digit pair has a preimage. |
| T4 | Given the [action and twist table](CHORD_PROOFS.md#3-agreement-and-the-private-inverse), either lift on each side gives the same two mask digits. |
| T5, T6 | Translation permutes the digit alphabet. The recipient recovers both message digits by subtraction. |
| T7 | Honest body digits are in range, re-encryption accepts and both parties obtain the same deterministic key. |
| T8 | For a decoded ciphertext with a valid mask, acceptance gives a message that re-encrypts to it. Any message producing that ciphertext equals the recovered one and implies acceptance. |

For canonical residues, sums, differences, negations and doubles lie in $[-p,2p)$. One correction by $p$ suffices. The model halves an odd residue by adding $p$ before integer division by two. This yields the unique residue whose double reduces to the input, equivalent to multiplication by $(p+1)/2$ in Python. Digit addition and subtraction similarly use one correction by $B$.

T7 and T8 fix a generated key and represent the salt and sender coefficient together by one header. They assume a deterministic header per message, a common pair of mask digits per relevant header and a deterministic key per message. They allow different messages to have identical headers. Equality of decoded triples stands for byte equality under canonical packing. The model assumes honest validation succeeds. It does not derive the action laws, implement the parser or hashes, verify Python execution, or check the security reductions.

Z3 4.13.3.0 returned `unsat` on all nine negations. Both controls returned `sat`. C1 admits an honest exchange with distinct inputs and both body digits changed. C2 admits formal inputs with different labels. To repeat from the repository root with the Z3 shared library installed, run

```sh
python3 -I -S research-isogenies/round18/check_chord_model.py
```

The [runner](check_chord_model.py) checks the labels and results in order and fails on missing, extra or unknown answers. The SMT-LIB file also stands alone for use with a solver.

## Reproduce from the repository root

The following implementation checks use Python 3.10 or later and its standard library. They run independently of the optional Z3 check.

```sh
python3 -m unittest discover -s research-isogenies/round18 -p 'test_chord*.py' -v
python3 -I -S research-isogenies/round18/check_primes.py
python3 research-isogenies/round18/chord_demo.py --sizes
python3 research-isogenies/round18/chord_demo.py
python3 research-isogenies/round18/chord_demo.py --vectors
python3 -I -S research-isogenies/round18/check_chord.py
```

Append a label to either Chord script to select one profile. The last three commands can take several minutes. The alternate checker needs its two sibling arithmetic files and the public action records. For all Round 18 unit tests, omit the filename filter from the first command.

These results concern functionality and reproducibility. The symbolic checks rely on Z3 and the stated model. No independently checked proof certificate, external review, practical security rating or constant-time certification is claimed.
