# Byte-loop induction on the C source

The [harness generator](derive.py) copies the five function bodies directly from the source and injects loop contracts. Removing the contract must restore the exact body. The replay uses goto-cc and goto-instrument 6.11.0 to check frames, loop invariant entry and preservation, and a decreasing nonnegative integer for each loop. CBMC checks the resulting program with unwinding assertions. The small unwind limit belongs to the **transformed verification program**. The inductive loop rule covers all the original iteration counts in the harness.

## What was proved

The harness models a writable 66,049-byte array, one byte larger than the largest v1 encapsulation tape. The start position, length and observation index are symbolic. Only the ordinary live-span conditions constrain them. In particular zero length, an empty span starting at the end of the array, the entire array and observations outside the span are included. The observed initial values and choice bits or status are arbitrary. A separate source array is used for selection. The formulas concern one arbitrary byte. The frame, byte relation and cursor invariant hold after each iteration, including early exit at length zero.

| Function | Final value within the selected span | Checks per ABI |
| --- | --- | ---: |
| `ch_clear` | Zero | 71 |
| `wipe` | Zero | 71 |
| `finish` | Preserve for `CH_OK`, zero on every other integer. Return the success bit | 56 |
| `pick` | Copy the source byte exactly when the low bit is set. The source stays unchanged | 75 |
| `keep` | Preserve exactly when the low bit is set, otherwise zero | 48 |

Outside the span the initial byte must be preserved. CBMC checks the actual pointer increments and dereferences. The observations concern disjoint modeled arrays, an ordinary single-thread execution and the C model of volatile accesses. These results do not imply erasure of compiler-generated copies, registers, caches, caller-owned input objects, interrupted calls or arbitrary larger spans. For typed destinations the application of the byte proof requires the object-representation and access rules for the target.

## The six diagnostic failures

[RESULTS.txt](RESULTS.txt) preserves the extra unsigned wrap diagnostic in addition to the correctness proofs. On each ABI the diagnostic identifies precisely one operation in each of `finish`, `pick` and `keep`. Subtraction of a one bit from unsigned zero intentionally produces the maximum unsigned value. The script requires exactly that location and expression, including a nonzero diagnostic exit code. Any additional failed location stops the replay. The correctness runs use standard C unsigned arithmetic, demand the exact byte formulas, and keep signed overflow, access, pointer, unwind and loop-contract checks enabled. The two erase routines also pass the unsigned diagnostic. The table counts only the ten successful contract runs.

As a separate negative control, changing the zero store in a disposable copy to one must cause invariant preservation to fail. The original source stays unchanged.

## Replay

Run `sh verify.sh > /tmp/byte-results` and `diff -u RESULTS.txt /tmp/byte-results` in this directory. The pinned host has both sets of x86 development headers. Set `I386_HEADERS` for extracted i386 headers. All three CBMC suite executables and the compiler are required. The recorded hashes cover sorted property identifiers for each accepted run. They are consistency checks. Recalculation requires the solver.
