# C90 core API guards

These checks cover the size query, argument validation and initial output clearing in `ch_keygen`, `ch_encaps` and `ch_decaps`. They complement [dispatch](../dispatch/) at the boundary with the cryptographic operations. The checked wrappers have their own contracts.

## Results

CBMC 6.11.0 verified all 63 jobs. All `unsigned` profile values and every combination of independently chosen `size_t` lengths are in scope. This includes zero, unsupported profiles, lengths exceeding the library maxima and the largest representable lengths. Null and present arguments vary independently, including the RNG function and state. No input filter excludes a size or profile.

For `ch_get_sizes`, a null output or an unsupported profile returns `CH_INVALID`. The fields of a supplied structure retain their original values on failure. Success returns `CH_OK` and sets each field to the corresponding byte count below.

| Profile | Public key | Secret key | Ciphertext | Message |
|---|---:|---:|---:|---:|
| 128 | 65 | 38 | 250 | 130 |
| 192 | 97 | 52 | 374 | 194 |
| 256 | 129 | 66 | 498 | 258 |
| 0, only with `CH_TEST_TINY` | 1 | 2 | 4 | 2 |

The shared key is 32 bytes. Profile zero also runs through the production model, where it is unsupported.

For each of the three operations, failed initialization returns `CH_INVALID` before any output clear. This includes unsupported profiles. After successful initialization, the code clears **each non-null output with its exact expected length** independently, in argument order. Other outputs receive no clear. An exact-length output therefore needs a live writable buffer even when a different argument is invalid. The operation then follows these rules.

| Entry | Result before the remaining computation |
|---|---|
| `ch_keygen` | `CH_INVALID` if either output or the RNG is null, or either output length is wrong. Otherwise enter the remaining code. |
| `ch_encaps` | `CH_INVALID` if the ciphertext, shared key, public key or RNG is null, or any of their buffer lengths is wrong. Otherwise enter the remaining code. |
| `ch_decaps` | `CH_INVALID` if the shared key, ciphertext or secret key is null, or the shared key or secret key length is wrong. Otherwise a wrong ciphertext length returns `CH_REJECT` before parsing. With all these checks passed, the parser runs once. Failure returns `CH_REJECT` and success enters the remaining code. |

The RNG is never invoked by these prefixes. A null state alone does not fail their checks. Subsequent use must satisfy the provider's contract. The harness marker `ENTER_CORE` denotes reaching the end of a copied prefix. It makes no prediction about how the rest of the operation will return or what it will write.

## How to replay

Run `./check.sh` from this directory. The script needs a POSIX shell, Python 3, `sha256sum`, `diff`, CBMC 6.11.0 and a GCC-compatible C compiler with 64-bit and 32-bit development headers. Set `CBMC` and `CC` to alternate executable paths if needed. On Debian-style installations an unpacked directory containing architecture-specific 32-bit headers can be supplied through `I386_HEADERS`. The script adds that directory followed by `/usr/include/x86_64-linux-gnu` for the i386 checks.

The script verifies the reviewed source hashes, regenerates the include file, syntax-checks the harness with strict C90 flags, runs CBMC serially and compares both records. [CBMC.txt](CBMC.txt) lists results by job and includes the generated source digest. [Properties.txt](Properties.txt) lists distinct property results across jobs, with line numbers relative to the generated include file or [guard.c](guard.c). To inspect those files, use an empty temporary directory as follows.

```sh
out=$(mktemp -d)
./run.sh "$out" > "$out/CBMC.txt"
cat "$out/guards.inc"
```

| Model | Pointer and size widths | Limb width |
|---|---:|---:|
| x86-64 LP64 | 64 | 32 |
| x86-64 LP64 with `CH_SMALL` | 64 | 16 |
| i386 ILP32 | 32 | 16 |

Each model runs four entry checks in production and again with `CH_TEST_TINY`, plus 13 independent clearing checks. The harness checks the assumed type widths and constants at compile time. CBMC runs with unwinding assertions enabled at 501, beyond the longest clear of 498 bytes. Bounds, pointer validity and overflow, integer overflow, division and shift checks are enabled. These are source-level checks under CBMC's C and library models.

## Proof boundaries

[extract.py](extract.py) copies the complete `ch_get_sizes`, `output` and `ch_clear` bodies. It copies contiguous prefixes of the three operations and `ch_init` from the files pinned in [Reviewed.sha256](Reviewed.sha256). Insertions close each prefix with a return marker or model result and use unevaluated `sizeof` expressions for declarations only needed later.

* The actual `ch_init` prefix zeroes the local context and tests the actual size query. For supported profiles the remaining initializer has an arbitrary success bit. Its contract preserves the size fields on success and has no access to the caller's buffers.
* The `unpack` substitute checks non-null arguments and single invocation and returns an arbitrary success bit. It models no reads, writes or arithmetic. The prefix check establishes when it is called and how its result affects control flow. Validation of the ciphertext bytes belongs to the parser.
* Non-null inputs and RNG state use legal one-past sentinel pointers so that an attempted dereference inside the copied guards fails a pointer check. This tests the absence of such reads up to the modeled calls. Real callers must supply the live disjoint objects and initialized inputs required by [chord.h](../../chord.h). The harness uses one representative callback with a call flag and permits a null callback.
* Clearing is checked by composition. Only within `output`, a macro directs the call to `event_clear`. The harness checks the exact number, order, destination and length of clears, the finite set of permitted widths and writability at an arbitrary in-range byte. Each writable output occupies the suffix of a distinct live array with exactly the permitted space remaining. A present output for which no write is permitted points one past the array.
* The 13 standalone helper checks execute the original volatile `ch_clear` loop on initially arbitrary arrays of 1, 2, 4, 32, 38, 52, 65, 66, 97, 129, 250, 374 and 498 bytes. Each checks that an arbitrary in-range byte is zero on return. The helper accesses bytes through its destination pointer alone. Applying those results at the logged calls uses the ordinary C contract of a live writable byte span of that length. This composition and source extraction are review boundaries. There is no single inlined proof of the entire KEM.

These results cover argument guards and the specified clearing behavior. They make no guarantees for dangling, overlapping or undersized buffers, arbitrary uses of `ch_clear` at other widths, structure padding, real RNG behavior, the omitted code, compiler output, timing, cryptographic assumptions or deployment safety.
