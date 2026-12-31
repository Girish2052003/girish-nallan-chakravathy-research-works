# The bounded C90 build

`chord.h` is the public interface. The five implementation units are `chord.c` (API and codecs), `field.c` (integer and Montgomery arithmetic), `shake.c` (SHAKE256), `point.c` (batch parameters) and `action.c` (validation and scheduled isogeny evaluation). No Python, OS calls, inline assembly, heap allocator, external crypto library or compiler-specific integer extension is required by these units.

The optional [fixed-capacity interface](checked/README.md) clears the whole destination on failure and returns 1 for success or 0 for any failure. Its [CBMC checks](checked/CBMC.txt) cover dispatch and output handling with the core's write boundaries as a premise. The five original files remain unchanged.

## Build and run

From this directory, the following commands build the library and demonstration with GCC or a compatible C compiler. The demo reads a user-supplied binary entropy stream. Use a trusted OS source such as `/dev/urandom` on Linux. Only run research experiments.

```sh
make
./chord_demo 128 /dev/urandom
make check
```

`make` builds `libchord.a` for the core API and `libchord-checked.a` for the core plus checked API. Use one archive per executable. Keep `checked/checked.h` and `chord.h` in their relative locations for the checked caller. The [single-file checked build](single/chord_checked.c) also contains the complete core. Verify its origin with `sh checked/amalgamate.sh | cmp - single/chord_checked.c`. The optional `CH_DEMO` example uses the core API in both files.

The core library is available as [one C file](single/chord_bounded.c). Run `sh amalgamate.sh | cmp - single/chord_bounded.c` to verify its origin. Compile either the five implementation units or this one file. Keep `chord.h` for the caller. For example, the following command builds the single-file demonstration.

```sh
cc -std=c90 -pedantic-errors -O3 -DCH_DEMO single/chord_bounded.c -o demo-single
```

The code requires eight-bit bytes and adequate stack space. It selects 32-bit limbs only with a 32-bit unsigned int and an unsigned long holding at least 64 bits. Other targets use 16-bit digits with an unsigned long accumulator. `-DCH_SMALL` forces the latter path. `-DCH_TEST_TINY` adds profile 0 with modulus 419 for testing only. The test tools target a Unix-like development host.

## Caller contract

1. Call `ch_get_sizes(profile, &sizes)`. Supply separate, live, nonoverlapping objects of the stated byte lengths, initialized where read. The profile is external to the encoding. The shared-key length is `CH_KEY_BYTES`.
2. Pass an entropy callback and its state to `ch_keygen` and `ch_encaps`. A nonzero callback result promises that every requested byte was freshly filled. A short read must return zero. The library cannot check uniformity or independence.
3. Pass the original local secret key and received ciphertext to `ch_decaps`. Only `CH_OK` permits using an output. Treat every failed exchange as failed and discard its outputs. Clear private buffers with `ch_clear`. No guarantee covers other copies in registers, the stack, runtime, entropy provider or storage.
4. After context initialization, the core clears each non-null output of the exact declared size independently. Failed initialization, including an unsupported profile, leaves outputs untouched. A wrong-size output also stays untouched. See the [argument checks](verification/guards/README.md). Buffer capacity is a caller obligation even when a length argument is accepted.

| Status | Meaning |
| --- | --- |
| `CH_OK` | The operation completed |
| `CH_INVALID` | Unsupported profile, invalid API inputs, invalid recipient public key or detected invalid local secret |
| `CH_RANDOM` | The supplied callback reported failure |
| `CH_REJECT` | Ciphertext length, format, validation or full re-encryption comparison failed |
| `CH_INTERNAL` | A required action failed in the bounded evaluator |
| `CH_RETRY` | The key or message sampling pool had no eligible candidate |

These status codes distinguish local failures. Their observability must be accounted for before applying an idealized rejection model. They are unsuitable as detailed network error responses.

## Additional execution checks

`sh tests/extended.sh asan` builds the core with both AddressSanitizer and UndefinedBehaviorSanitizer for full-size exchanges. Use `small` for 16-bit digits on the host, or `i386` for a static 32-bit build with `CC32` and `I386_RUNNER`. The latter defaults to `qemu-i386` and can be set to an empty string on hosts with native i386 support. The `checked` mode builds the checked single-file version and drives both selection pools to their final entries. [Memcheck](verification/ct/README.md) has a separate driver.

## Bounds and deviations from the ideal algorithms

Key generation evaluates two tapes, selects the first eligible nonidentity value and treats a required arithmetic failure before selection as terminal. A callback failure on either draw terminates the operation. Encapsulation requests 256 candidate messages, masks unused high bits, and selects the first below `B²`. All draws are required even if selection succeeded earlier. The finite pools can be exhausted.

Each action uses 56 rounds, grouped in batches of at most 24 degrees. The active prefix includes every degree for 18 rounds, up to 24 for six more, up to six for eight more and only the first for the remaining 24. A selected step consumes one pending signed unit only when its required values pass the guards. The status includes the final pending-exponent check. No universal completion theorem is assumed by the caller.

The public validator has data-dependent control flow. Secret processing uses fixed schedules and masked selections in several places. The compiler, target, entropy callback, exceptional returns and machine leakage model all matter for any constant-time claim. The implementation is experimental.
