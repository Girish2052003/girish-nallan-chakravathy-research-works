# Compositional checks on the C implementation

The Frama-C Eva runs use the Manganese 25.0-beta release with its default library models. They check reached operations and assertions in several separately analyzed programs. A summarized call must satisfy its own contract whenever a caller uses it. Results by program, including reached statement counts, are in [API.txt](API.txt) and [GROUP.txt](GROUP.txt). The additional [prefix check](PREFIX.txt) uses CBMC 6.11.0.

Run the following commands in this directory.

```sh
sh run.sh
sh group.sh
sh prefix.sh
```

`FRAMAC` and `CBMC` can specify executables. For ILP32, see [the header setup](../bmc/README.md). Leave `CASES`, `COUNTS`, `PROFILES` and `MODELS` unset to reproduce the full Eva matrices. Each Eva runner requires a completed analysis, no reported alarms, all reached logical properties valid, and no unknown, invalid or nontermination marker. The percentage of reachable statements within a test program differs between drivers. A zero-alarm summary makes no claim about excluded code.

## Public APIs

[api.c](api.c) analyzes setup, generation, sending and receiving on each production profile, using x86-64 with 32-bit limbs, x86-64 with 16-bit limbs and x86-32 with 16-bit limbs. The runner inserts only Eva partition directives before the three combined status returns, then removes them from a copy and compares the resulting bytes with [chord.c](../../chord.c). It also splits the three kinds of return from the message sampler. This separates failure paths from paths supplying initialized data.

* `dimensions` runs the C initializer and checks its success, profile number, degree count, limb count, salt width, byte lengths, prime range and modulus bit length.
* The three caller drivers give the API full-length, live, disjoint buffers with arbitrary initial bytes. The provider writes arbitrary bytes and may fail or succeed. The runs check the sets of possible status codes, the output array accesses and initialization conditions at the monitored helper boundaries.
* The callers use a separate context with fixed dimensions and arbitrary remaining data. The group operation writes an arbitrary initialized result and returns a Boolean. Validation returns a Boolean. SHAKE checks its input length and initialization before supplying arbitrary output. The ACSL summaries of `append` and `pop` constrain readable and writable ranges and initialized outputs. These contracts separate the caller code from nested arithmetic. They require separate verification.

## Group action and validator

[group.c](group.c) supplies initialized but otherwise arbitrary field outputs. The drivers enforce ranges on counts and public degrees where the loops use them. The runner inserts summary macros into [action.c](../../action.c), then verifies by byte comparison that reversing the insertion restores the source.

| Driver | Body under analysis | Main call boundary |
| --- | --- | --- |
| `ladder` | Scalar multiplication with distinct or shared input/output | Field calls |
| `images` | Isogeny quotient and two point images | Field calls |
| `candidate` | One action slot | Ladder and quotient contracts |
| `schedule` | Action rounds and batches at each degree count | Ladder and slot contracts |
| `subtree` | One collector activation for every count from one through the profile count | Child count strictly decreases, returned status and write frame |
| `validation` | Outer validator with initialized public input | Scalar multiplication and collector summaries |

The first three programs run once per machine configuration at the largest table capacity. The other three run separately at 75, 104 and 131 degrees. In [children.h](children.h), scalar multiplication may fail without initializing the destination. A successful call must initialize it. The recursive summary checks the strictly smaller count and the live input ranges, then permits arbitrary updates to the marked degrees and bound. The subtree harness uses a fully initialized arbitrary table of in-range indices, including the unused tail. These checks cover one activation and its call sites. They do not execute an unbounded recursive tree.

## Compact index construction

[prefix.sh](prefix.sh) extracts the one-statement loop body that fills the unseen-index array. [prefix.c](prefix.c) uses arbitrary byte flags, data words, loop index `i`, live-prefix length and observed array index. Given `count ≤ i < CH_MAX_N`, the count increases by one exactly for an unmarked entry, never exceeds `i+1`, and any newly occupied slot receives `i`. Every other slot is unchanged. The proof of an entire prefix additionally uses the elementary induction from count zero and `i < c->n ≤ CH_MAX_N`. CBMC checks the single step on both ABIs.

## Limits

The Eva and CBMC models have different memory semantics. Their results are recorded separately. No automatic composition theorem connects them. The analyses assume valid caller storage, truthful lengths, the indicated helper effects, normal returns and the specified target architecture. They leave functional group arithmetic, exceptional behavior, total termination, full-stack bounds, compiler preservation and side channels outside these checks.
