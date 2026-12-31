# Tape initialization and byte correspondence

This supplement checks the tape API with Frama-C WP and its RTE initialization guards. It adds byte postconditions to the [base deductive checks](../deductive/). The [public contract](../../tape/tape.h) requires fresh independent uniform entropy in disjoint live storage.

The [record](RESULTS.txt) covers 429 discharged obligations per machine model, including 68 runtime checks and 45 initialization guards. Across three models that is 1,287 obligations, with 204 runtime checks and 135 initialization guards. The same source properties recur across models. The negative control is counted separately.

## Replay

Run these commands in this directory with Python 3.11 or later. The reference toolchain uses Frama-C 25.0-beta (Manganese), Why3 1.5.1, Qed, CVC4 1.8 and Z3 4.13.3. Set `FRAMAC_WP` to a matching Frama-C executable or launcher if needed.

```sh
python3 -IBS verify.py --inventory
python3 -IBS verify.py
```

The first command checks the published source digests, model and function selection, property names, multiplicities and totals internally. The second runs fresh proofs and compares the results. Pass `--work` with a fresh directory to keep the generated C, WP logs and JSON. For a separate new report use `--record` and redirect standard output. `python3 -IBS extract.py` prints the annotated input.

The three WP machine models are `x86_64`, `x86_32` and `x86_16`. Every selected function is included in runs with `-wp-rte`, `-rte-initialized`, the typed memory model, `-wp-volatile` and `-wp-check-memory-model`. The two groups select a different solver order. The report counts each discharged obligation once, even when a prover first returns unknown or times out. Runtime and initialization counts are subsets of the total, with initialization also included in runtime. The line after each function lists the WP property names and their goal counts. A negative control changes one subtraction to leave one extra byte. The remaining-length goal must stay unproved on that disposable LP64 input.

## Established contracts

* Production size queries cover every unsigned profile, with `CH_TEST_TINY` off. They return twice the secret-key byte count or 256 times the message byte count when representable. Unsupported or overflowing results return zero. In the 16-bit size model the profile-256 encapsulation request needs 66,048 bytes, so it cannot pass the size guard.
* The reader accepts exactly a positive request of the configured width that fits in the remaining span. Rejection changes nothing and needs no valid output span. Acceptance initializes every requested byte, exactly copies the original input prefix, preserves source initialization, advances by that width, decrements the remaining count by the same amount and keeps the stride. Both behaviors are checked for coverage and disjointness.
* The proof client `draw_rows` quantifies over any positive row count and width whose mathematical product equals the supplied length. It composes calls on the same cursor. The final assertion checks exhaustion. Its destination is fully initialized and equals the complete original input byte for byte. This includes the counts 2 and 256 when the corresponding tape is representable. `extend`, `slice_ready` and `join_rows` prove the prefix and suffix facts by induction. These clients are proof code. They do not execute inside the released KEM.
* Each wrapper accepts exactly when its pointer and length gates pass, the checked call succeeds and no bytes remain. It supplies the correct width, initialized tape and the reader function to the checked call. Every non-null tape is zeroed for its full declared length on return. Every non-null destination has initialized array members on return, with all member bytes zero on failure. Incorrect lengths need writable storage for clearing. Input initialization is required only when the wrapper dispatches.

## Source correspondence and premises

[extract.py](extract.py) reconstructs the complete tape source from the prefix and five extracted definitions and checks byte equality. It also selects the sizing and clearing functions from [field.c](../../field.c). Its typed substitutions are counted and inverted byte for byte. Those checks track the mapping. The following semantic premises remain.

1. The caller supplies live objects, initialized scalar arguments, and the specified validity and separation. On reader success the cursor, full source suffix and output span are disjoint. The cursor is a real initialized object. Its private pointer survives a round trip through `void *`. The proof uses a typed pointer instead. The ordinary C library contract for nonoverlapping `memcpy` is represented by the proved byte loop `copy_row`. WP issues a dependency warning for `state->next` because no `from` clause is claimed. Its value, initialization and write frame have explicit proof obligations.
2. The size lookup is called with a valid local structure. Only its status and the two consumed size fields are specified here. The wrappers permit null inputs on guard paths. For encapsulation a non-null public-key span must be readable, initialized and disjoint when dispatched.
3. The checked operations are external contracts in [contracts.acsl](contracts.acsl). They may modify the destination and cursor. They must return a bit, leave a readable residual count, initialize all output members and clear them on failure. They must respect object lifetimes and keep provider state private. The declaration block introduces two unconstrained propositions and no axioms. They record success and whether the residual is zero for one call. All four combinations are allowed, including success with unused bytes. This is a per-call theorem. The connection from the checked operations through the cryptographic core to a particular sequence of provider calls remains a premise.
4. The volatile clearing view establishes the write frame and access checks. Exact zeros use a second view in which the volatile store is an ordinary byte store. This requires private ordinary storage without interference. Clearing a destination structure is projected to clearing its two arrays. The cursor wipe gets a frame contract and the cursor is never read afterwards. These proofs make no claims about padding bits, pointer representations after erasure, compiler removal of writes or physical remanence.
5. The proof trusts the typed C projections, frontend, proof generators and solvers. It concerns source-level behavior on normal return. Entropy generation, compiler refinement, machine-level timing, cryptographic assumptions and full KEM security remain outside this result.
