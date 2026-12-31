# Conditional stack-use bounds for the pinned x86-64 objects

These are upper bounds in bytes **below RSP at entry, plus an external allowance E**. The hypothesis on E matters even for the checked wrappers. It must bound the additional depth below any external callee's own entry RSP, including its transitive callees, red zone, and any linker stubs or provider machinery used on that path. The calling program and the incoming return address must fit separately.

| Entry | 32-bit limbs | 16-bit limbs |
| --- | ---: | ---: |
| `ch_keygen` | 10,168 + E | 10,168 + E |
| `ch_encaps` | 13,512 + E | 13,480 + E |
| `ch_decaps` | 14,056 + E | 14,008 + E |
| `ch_checked_keygen` | 10,264 + E | 10,264 + E |
| `ch_checked_encaps` | 13,640 + E | 13,608 + E |
| `ch_checked_decaps` | 14,168 + E | 14,120 + E |

The numbers describe the two specific GCC 14.2.0-19 `-O3` object sets in the [core](../trace/README.md) and [wrapper](../checked-trace/README.md) analyses. They give a conditional bound on a simultaneous chain of active calls. They are unsuitable as standalone operating system stack settings.

## Derivation

[derive.py](derive.py) recompiles both configurations and requires the recorded object and text hashes. The shared [stack-depth analysis](../trace/frame.py) propagates the RSP adjustment at each instruction. Inconsistent joins and unbalanced returns fail the check. Each local maximum reserves the entire 128-byte System V AMD64 red zone. A CALL adds the parent stack adjustment at that instruction and eight return-address bytes. A tail transfer occurs at zero depth and introduces no return-address charge. The three external targets are `memcpy`, `memset` and the entropy provider.

[The 751 site records](Sites.tsv) cover 96 local maxima, 592 internal transfers in the core objects, 18 calls in the wrappers and 45 external sites. Each numeric certificate entry carries the caller, destination, instruction offset and charge. A zero destination denotes a terminal observation. It can include up to E bytes. No external call is recursively expanded.

The script computes an upper bound per function by omitting the self-edges of `collect` and charging every entry from a different function for eight additional calls of at most 544 bytes. It rejects any other cycle. [Budget.lean](Budget.lean) checks that the proposed numbers dominate every edge charge. Induction on the active path gives `path_bound`. The [binary split theorem](../stack/Depth.lean) bounds a positive count of at most 131 by nine simultaneous collector activations, including the initial activation. The hypothesis `Counts` ties a positive number of observed self-transfers to such a split chain. The generated [twelve entry bounds](Limits.lean) follow by kernel reduction and application of `budget`.

## Remaining premises and replay

The proof assumes faithful extraction and decoding, the prescribed ABI and object layouts, valid initial stack and red zone, and a real chain represented by the extracted transfers with the stated recursive counts. The [collector checks](../composition/README.md) and [recursive slices](../ranges/README.md) supply separate evidence. Lean does not derive these premises directly from x86 semantics. The analysis excludes asynchronous interruption, faults, unexpected symbol interposition, incorrect caller objects, alternative builds and any external activity beyond E. A stack budget says nothing about confidentiality or which bytes inside a frame are initialized.

Run `sh check.sh` here on the pinned Linux x86-64 toolchain with Lean 4.19.0, GNU binutils 2.44, GCC and Python 3. It rebuilds and compares the extracted records and Lean source, then recompiles the local proofs in a temporary directory. [CHECKS.txt](CHECKS.txt) is the recorded output.
