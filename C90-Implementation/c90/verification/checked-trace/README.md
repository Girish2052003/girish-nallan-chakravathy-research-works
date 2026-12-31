# Status handling in the checked wrappers

Run `./check.sh` here with the toolchain documented in [the core trace package](../trace/README.md). The script checks the hashes of [checked.c](../../checked/checked.c), [checked.h](../../checked/checked.h) and [chord.h](../../chord.h). It builds the wrapper translation unit with `-O3 -std=c90 -pedantic-errors -Wall -Wextra -Werror`, then repeats the build with `-DCH_SMALL`. The two relocatable x86-64 objects were byte-identical. [Report.txt](Report.txt) pins the objects, generated Lean sources and normalized instruction sequences. [CHECKS.txt](CHECKS.txt) records the Lean dependency reports.

| Function | Output bytes | Reached sites | Edges | Conditional branches | Loop PC |
|---|---:|---:|---:|---:|---|
| `ch_checked_keygen` | 195 | 61 | 65 | 4 | `0x80` |
| `ch_checked_encaps` | 530 | 67 | 73 | 6 | `0x180` |
| `ch_checked_decaps` | 32 | 70 | 77 | 7 | `0x260` |

[The analyzer](audit.py) checks public branch and address dependencies in the complete wrapper functions, including both early returns and the inlined `finish`. It reuses the neighboring graph verifier and checks the outgoing register and stack arguments to the core operations. Each graph gets its own `Safe` and `Compares` proof. Each wrapper needs a public profile lookup result plus two public size words. Their exact locations in `ch_sizes` are checked against the object layout. All pointer values, profile identifiers, input lengths, ABI continuations and guard decisions must agree. Secret key bytes, the underlying KEM status and the output bytes before masking can differ.

## What happens after a core call

GCC emits `TEST EAX,EAX` and `SETE AL`. The loop loads one byte, tests AL and conditionally moves a zero register into EDX. It increments RBX and writes DL at RBX−1. The conditional jump reads the result of comparing the incremented pointer with the public end address. The only status-dependent choice in this loop is a register selection. The return value deliberately exposes one success bit.

[Finish.lean](Finish.lean) checks that the selected byte equals the C mask operation for every 32-bit status and byte. It proves preservation on success, zeroing on failure, and the zero-extended return bit. For each of the three exact capacities, it proves that the modeled execution visits every output byte once in increasing order and produces identical load addresses, store addresses and JNE decisions for arbitrary statuses and contents. The destination must be live, initialized and writable throughout the loop, with a nonwrapping one-past-end address.

This evidence applies to the emitted wrapper instructions under the [core model and trust boundaries](../trace/README.md). The external calls are summarized. Their correctness, the caller's object contract, ABI preservation, correct helper and callback effects, and faithful instruction lifting remain premises. The checks do not establish linked-program timing behavior, hardware behavior of `CMOVE`, or secrecy of the returned success bit. The separate [wrapper tests and bounded checks](../../checked/README.md) address the source interface.
