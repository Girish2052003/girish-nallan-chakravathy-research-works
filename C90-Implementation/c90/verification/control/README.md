# Bounded C90 API control proofs

These two files are a new, hand-written Lean 4 model of `chord.c`. The proofs use Lean Std 4.19.0. Run `./check.sh` here with GNU `sha256sum` and the matching `lean` on PATH. The script checks the reviewed C and header hashes, builds in a temporary directory, treats warnings as errors, and reports the axioms of the main theorems. `checked.txt` records the replay.

## What the proof checks

- `pick_eq` and `keep_eq` prove the mask operations for every byte of arbitrary-length buffers. `lowByte` connects the 32-bit and 64-bit unsigned mask expressions to the byte model for Boolean inputs.
- `keygen_exact` covers two entropy calls. Any failed entropy call wins, even after a successful choice. With both tapes present, an action failure before a choice returns `CH_INTERNAL`. The first nonzero computed public value wins. Two completed zero results return `CH_RETRY`. `canonical_nibble` checks the odd-count secret mask.
- `draws_exact` proves first eligible selection by induction on the list of observations. A failed entropy call anywhere overrides earlier eligibility. `tape_count` specializes the sampling limit to 256. `Sampling.lean` proves the decreasing top-byte mask loop, models the byte borrow using modular subtraction at unsigned widths 16, 32 and 64, and proves comparison against the big-endian bound. `encaps_from_raw` composes that result with the selection theorem.
- `encaps_exact` covers public-key checks, failed entropy, no eligible message, failure of the encryption callback and success. No eligible draw has priority over the dummy encryption status.
- `matches_iff` proves that OR-ing all byte XORs gives zero exactly for equal ciphertexts. `decaps_exact` separates invalid arguments, rejection of a bad ciphertext length or failed unpack, invalid secrets, internal failures, mismatched ciphertexts and successful return. A computed zero public key sets the invalid bit only if the base action succeeds. `dec_accepted` identifies the exact acceptance predicate of the final stage.
- `keygen_failure`, `encaps_failure` and `decaps_failure` cover every non-success status after context initialization. Each present, correctly sized output becomes all-zero. A wrong-size or absent output is represented by an unchanged token. Failed initialization leaves all outputs untouched. `output_rules` and the three `*_exact` results cover these early exits.

## Interpretation and trust boundary

Profile-dependent sizes, parity, context initialization and validation outcomes are inputs to this model. Use the actual profile lengths in `ch_get_sizes`, the 32-byte key length, and the secret exponent count from `ch_init`. Supply disjoint live objects meeting the public header contract. The model takes each computation result with its observed success bit, its data and the indicated zero tests. In the sampling proof the supplied bound encodes B² and the encryption callback includes decoding the selected bytes. It represents the 256 possible RNG responses as a tape, consumed only up to the first failure. No independence or probability law is used.

A digest match pins the reviewed source. The translation to Lean, correct implementation of the callbacks, the relation between wire data and the abstract values, and the finite-width arithmetic contracts underlying their construction remain separate obligations. An equality in this value model does not certify C pointer validity, erase local machine state, specify an execution trace, or establish constant-time behavior, security, or unconditional success.
