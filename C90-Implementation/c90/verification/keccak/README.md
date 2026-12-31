# SHAKE256 computation and Chord byte agreement

The [Lean replay](CHECKS.txt) covers 32 new theorems about word and byte operations, all 24 rounds, the sponge and the deterministic Chord API. [CBMC round checks](ROUND.txt) and [sponge checks](SPONGE.txt) target the C source using separate functional references. No distributional or ideal-hash property follows from these checks.

## Replay

From this directory use

```sh
sh check.sh
sh round.sh
sh sponge.sh
```

The first command requires Lean 4.19.0, Python 3 and `cmp`. The other two require CBMC 6.11.0 with GCC multilib headers. The round replay uses the built-in SAT solver and Z3 4.12.6 on PATH. `CBMC` and `I386_HEADERS` select alternative installation locations as in the [CBMC guide](../bmc/README.md).

## Lean refinement

[The table reader](tables.py) extracts the literal rotation offsets and round constants from [shake.c](../../shake.c) and the replay compares the generated file with [ShakeTables.lean](ShakeTables.lean). [Keccak.lean](Keccak.lean) checks every offset against the coordinate walk and the 24 constants against the seven-bit-per-round LFSR. The pairs in the Lean file are high then low. The C structure stores low then high.

The proof checks both directions of the π mapping, lifts the [word identities](../lanes/README.md) to a whole state, proves a split round implements the 64-bit equations and then proves equality for any list of round indices. `keccak_f` instantiates all 24 indices in order. The reference equations follow [FIPS 202](https://doi.org/10.6028/NIST.FIPS.202).

[Sponge.lean](Sponge.lean) checks little-endian byte insertion and extraction, the rate cursor, message consumption, suffix and final padding bits including a shared last byte, and arbitrary output lengths. It relates the deferred permutation at the C output sentinel to a 64-bit model with a ready output state. `all_messages` and `shake_length` are universal over finite byte lists and natural output lengths.

[UseShake.lean](UseShake.lean) instantiates the [deterministic XOF interface](../../../assurance/standalone/API.lean). It proves that converting the digest to an integer and encoding it preserves the bytes. `shared_bytes` gives the tag-72 result. `shake_agreement` and `shake_acceptance` retain the original abstract action, valid generated key and honest validation hypotheses. The bounded action evaluator remains a separate obligation.

## Source checks

[round.sh](round.sh) extracts the existing permutation with a symbolic round in place of its outer loop. The inverse text transformation must reproduce `shake.c` exactly. All 1,600 lane bits and the valid round index are arbitrary. [round.c](round.c) generates constants independently, uses 64-bit words and pulls the inputs to π by the inverse coordinates. It checks every output half against the original round body, preserving the 32-bit invariant for the next iteration. The verifier-only reference uses `unsigned long long`. The library remains C90. The four checks repeat each machine model with two solvers.

[sponge.sh](sponge.sh) leaves the C input, padding, output and wipe loops in place. At both permutation call sites it substitutes a monitor. [sponge.c](sponge.c) checks every byte of the entire 200-byte input state, including the capacity, against the expected XOR of the previous result and the current block. The monitor supplies a fresh, unconstrained 200-byte result at each call. The driver checks the output bytes and exact call count. This is a framing theorem independent of any permutation assumption.

| Application | Input bytes in profile order | Output bytes in profile order |
| --- | --- | --- |
| Batch parameter | 83, 116, 147 | 65, 98, 129 |
| G | 220, 316, 412 | 93, 136, 178 |
| H | 220, 316, 412 | 32, 32, 32 |

The parameter width in [point.c](../../point.c) is the ceiling of the bit length of the modulus divided by eight. The earlier profile 192 test used the folded public-key width of 97 in this position. The 777-bit modulus instead requires 98 bytes. The current matrix tests 116 input bytes and 98 output bytes for that parameter and keeps the 115/97 pair as an additional boundary case. The public-key width used in G and H remains 97.

The nine application pairs and six boundary cases run on both LP64 and ILP32, including a 135-byte tail, a full rate block and zero-length output. The driver bounds are fixed to those cases, with unwinding assertions enabled. The solver checks and Lean proofs have separate semantics. Their correspondence depends on the table reader, the source transformations, C and solver semantics, review of the mathematical definitions and the call-frame contracts. There is no verified compiler or automatic C-to-Lean translation here.
