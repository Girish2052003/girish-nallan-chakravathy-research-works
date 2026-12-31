# A fixed-capacity C90 interface

[checked.h](checked.h) and [checked.c](checked.c) wrap the existing bounded API. Use `make -C c90 libchord-checked.a` from the package root to build the complete library. Another option is to compile just [one source file](../single/chord_checked.c). You can also compile `checked.c` alongside the five original library files, or link it to `libchord.a`. The wire encoding, randomness requests and candidate schedules stay the same. This layer is optional. Its Boolean convention differs from the original C API.

| Operation | Return value 1 | Return value 0 |
| --- | --- | --- |
| `ch_checked_keygen` | `pk` and `sk` contain the canonical prefixes for the selected profile | Entire non-null keypair cleared |
| `ch_checked_encaps` | `ct` contains the ciphertext prefix and `key` the 32-byte key | Entire non-null packet cleared |
| `ch_checked_decaps` | `key` contains the 32-byte key | Entire non-null shared output cleared |

Use `ch_get_sizes` for the wire lengths. Transmit only the public key prefix or the ciphertext prefix. The structs also contain local secrets and must never be serialized as packets. Unused array tails stay zero. A null destination returns zero. Every other destination must point at a live writable object of the declared type, disjoint from all inputs and callback state. Valid input lengths require that many initialized bytes. Callbacks have the [original contract](../README.md). Erase outputs with `ch_clear` after use.

For a non-null destination the wrapper first clears the complete object including unused space. Guards check profile, lengths, required pointers and callback availability. The core writes into the pre-cleared object. A final byte pass retains the result for `CH_OK` and zeroes it for every other integer status. A single failure code hides the detailed return code at this interface. The operation can still take different amounts of time, reveal the occurrence of a failure, or be interrupted before the final pass. No timing guarantee or automatic retry policy is implied.

## Verification

Run the following commands in this directory.

```sh
sh run.sh light
sh run.sh full
sh verify.sh
```

[The optimized and sanitizer runs](LIGHT.txt) cover both limb widths with GCC, including every individual entropy failure position on the tiny profile. Those failures occur after partially filling the requested buffer. The tiny mutation test starts with a successful shared key in the destination and checks that rejection erases it. A [32-bit replay](I386.txt) used the same light driver, GCC 14.2.0 with `-m32 -static -O3` and QEMU i386 10.0.13.

The [full driver replay](FULL.txt) passed for all three profiles and the tiny case. It supplies the zero exponent vector first, then the fixture recipient vector. It supplies 255 out-of-range candidates followed by the reference message. It checks all four transmitted or retained byte strings against the public fixtures, along with exact callback counts and unused tails. This exercises the far end of both selection pools.

[CBMC 6.11.0](CBMC.txt) checks three drivers on LP64 and ILP32. The model includes the exact wrapper implementation and the real size lookup and wipe routines. Profiles, lengths, initial destination bytes, pointer presence, provider availability, return codes, output prefix bytes and observed byte positions are symbolic. The unwind bounds exceed the respective full object sizes on the modeled architectures. Bounds, pointer, signed-overflow, division, shift and unwinding checks are enabled. All six analyses passed. The driver enforces at most one call, exact forwarded lengths and pointers, correct Boolean result, preservation of each successful output byte, zero tails and zero array contents after failure.

[The model](model.c) assumes a normally returning core that only writes inside the permitted prefixes and leaves all other objects intact. Arbitrary bytes in the prefixes include the effects of partial writes. The test callback stands for a non-null pointer. It does not model callback code, races, unwinding outside the function, misdeclared buffer capacities or hardware effects. The wrapper proof does not discharge the inner KEM contracts. The per-architecture property counts include generated checks and user assertions.

For the replay use GCC with multilib headers. `CBMC` can name an absolute solver path. `I386_HEADERS` can select unpacked Debian multilib headers as described in the [CBMC guide](../verification/bmc/README.md).

[Optimized wrapper traces](../verification/checked-trace/README.md) include a Lean model of the final byte selection, address sequence and loop branches for each capacity. See the separate ABI, compiler and call assumptions there.
