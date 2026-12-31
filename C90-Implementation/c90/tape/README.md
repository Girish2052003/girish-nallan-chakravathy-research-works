# Single-use entropy buffers for Chord v1

The [C90 adapter](tape.c) implements the random-byte provider used by the checked interface. This makes its byte consumption testable and keeps application callbacks out of the exchange. No pseudorandom generator, allocation, file access or entropy source is added to the library.

Call `ch_tape_keygen_bytes(profile)` or `ch_tape_encaps_bytes(profile)` first. A zero result means unsupported profile or an unrepresentable capacity. Allocate a separate mutable buffer of the returned length, fill it with independent uniform bytes from a trusted source, and check that the fill succeeded before making the call. Supply a live fixed-capacity destination. Keys, ciphertext, tape, input buffers and destinations must be disjoint. The caller must guarantee the stated storage and byte initialization, even on an error path.

| Profile | Key generation bytes | Encapsulation bytes |
| --- | ---: | ---: |
| 128 | 76 | 33,280 |
| 192 | 104 | 49,664 |
| 256 | 132 | 66,048 |

The encapsulation tape for profile 256 exceeds a 16-bit `size_t`. The corresponding size query returns zero on those systems. The alternative callback interface can request one block at a time. The library requires eight-bit bytes.

* `ch_tape_keygen(profile, &pair, tape, length)` consumes two candidate blocks.
* `ch_tape_encaps(profile, &packet, pk, pk_len, tape, length)` consumes 256 candidate blocks on the valid input path. The whole tape is cleared even on an earlier failure.
* `ch_checked_decaps` receives the unchanged wire format and requires no fresh tape.

The sender functions return one for success, zero for failure. **Every non-null tape is erased for its full declared length on normal return, including wrong lengths, invalid profiles and null destinations.** Never pass a length larger than the available writable storage. A failed call clears any valid destination. Do not retry with previously used entropy. Transmit only the public-key or ciphertext prefix. Erase the local secret outputs after use. This design does not ensure the quality of the provider, erase prior copies or handle faults and interruption.

## Verification

Run the following commands here, using CBMC 6.11.0, Z3 4.12.6, both sets of x86 headers, the host compilers, and an i386 runtime as described in the [replay guide](../../REPLAY.md).

```sh
sh verify.sh > /tmp/tape-cbmc
diff -u CBMC.txt /tmp/tape-cbmc
sh run.sh light
sh run.sh full
```

[model.c](model.c) includes the real size lookup and adapter. The cursor proof uses an arbitrary offset and remaining capacity in a 66,048-byte array, request size, permitted width from zero through 258, and byte index in a separate output buffer. It checks success exactly, pointer and length changes, preservation on failure, and the copied byte. Z3 handles the large symbolic array. A separate arithmetic check relates every block position, including the exhausted cursor, to the full length. The two wrapper checks monitor calls and one arbitrary output byte, with a nondeterministic checked-API result, residual length and symbolic pointer presence. They bound non-null tape lengths by 66,049, including a one-byte overrun of the required size. Larger invalid buffers require the general live-storage contract. Dispatch assumes the specified inner return and write behavior. The modeled erase call checks its actual arguments. The [byte-loop proof](../verification/byte-loops/README.md) handles the erase implementation. An off-by-one cursor mutation in a temporary copy must fail.

The [light](LIGHT.txt) tests and [full native](FULL.txt) test matrix cover invalid inputs, sentinel bytes before and after the tape, failure clearing and the last eligible slot in both pools. Profile zero is a tiny test-only build. The four builds use GCC, Clang with small limbs, GCC with AddressSanitizer and UndefinedBehaviorSanitizer, and static i386. The full tests are finite executions with public fixtures. Algebraic correctness, caller storage, confidentiality, target timing and independence of the entropy remain separate questions.

The [connected callback checks](../verification/provider/README.md) additionally follow the live reader through the checked wrappers into the actual provider calls in both consumers. The [WP supplement](../verification/tape-init/README.md) checks repeated consumption, initialization and the byte equations for the typed reader.

The full GCC, Clang-small and sanitizer transcripts matched for all profiles. The [i386 full-run log](I386.txt) records the tiny case and profiles 128 and 192. The emulated process was interrupted during profile 256. The [separate profile 256 checks](I386-256.txt) run the key generator with the last eligible tape, the encapsulator with the fixture public key and last eligible message, and the checked decapsulator with the fixture secret key and ciphertext. [The test](split.c) checks their outputs against the same published byte strings. Each invocation has its own process. These tests do not establish that the interrupted chained invocation returned normally. Replay the three operations with `sh replay-split.sh` in this directory. The original `sh run.sh full` replay still requires all four complete runs to agree and checks the published transcript spans. The separate [core emulation](../../evidence/i386-full.txt) predates the new tape API.
