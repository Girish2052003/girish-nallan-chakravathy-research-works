# Radix conversion in Chord C90

[append and pop in chord.c](../../chord.c#L46-L98) operate on a big-endian byte array and little-endian arrays of machine limbs. The Lean model follows the physical indices, the in-place writes, and the full-capacity limb arithmetic of the remainder register. CBMC checks extracted statements from those two functions with symbolic inputs. The link between the C postconditions and the corresponding Lean definitions requires human review.

## Arithmetic contracts

Let `m` be the public key width in bytes, `n` the accumulator width, `A` its initial unsigned value, `b` the value of `c->half`, and `v` the new digit.

* For `m ≤ n`, [arbitrary_append](Serialization.lean) gives the result even when a value does not fit. Its unsigned value is `((b mod 256^m) * A + (v mod 256^m)) mod 256^n`.
* With `v < b < 256^m` and `b*A+v < 256^n`, [append_no_loss](AppendLoop.lean) gives the exact `n` bytes of `b*A+v`.
* For a valid radix array with `0 < b` and capacity at least `2*b`, [full_pop](Layouts.lean) gives the `n` quotient bytes for `A / b` and every limb of the canonical remainder `A mod b`. It applies to arbitrary input bytes.
* [full_roundtrip](Layouts.lean) combines the hypotheses above to recover every input byte and every limb of the appended digit. The no-wrap condition matters. On wrapped results division acts on the truncated value.

[Layouts.lean](Layouts.lean) checks these dimensions by kernel reduction using the [field factor lists](../../../assurance/fields/Certificates.lean). It proves that `b` fits, that `b²` itself fits the message buffer and that `2^salt_bits * b³ ≤ 256^ct_bytes`. The bound on twice the radix uses the full 1,040- or 1,056-bit storage of `ch_num`.

| Profile | Digit bytes | Message bytes | Ciphertext bytes |
|---|---:|---:|---:|
| Test only | 1 | 2 | 4 |
| 128 | 65 | 130 | 250 |
| 192 | 97 | 194 | 374 |
| 256 | 129 | 258 | 498 |

## How to review the proof

[extract.py](extract.py) pins both C source hashes. It copies complete helper definitions for the host tests. It also checks that the extracted statement blocks and the expected loop controls reproduce both definitions byte-for-byte. The [native record](results/native.txt) gives the line ranges and hashes. [cuts.c](cuts.c) compiles the blocks with the original [field.c](../../field.c).

| CBMC driver | Source condition and result | Lean proof |
|---|---|---|
| `setup` | All eight width pairs. The two calls to `ch_write` and the zero prefix yield the required bytes of arbitrary input limb arrays. Checks compare with packed shifts by `8*i`. | [Serialization](Serialization.lean) shows that the shift equalities uniquely determine the two encodings. |
| `multiply`, `propagate` | Arbitrary legal indices, byte contents and carry below 256. The sum is at most 65,535 or 510 respectively. The store is its low byte, the new carry is the quotient by 256, and any other watched byte is unchanged. | [ByteMemory](ByteMemory.lean) proves bounds, index identities and the split at `min(m,n-i)`. [AppendLoop](AppendLoop.lean) inducts over the physical stores, rows and both phases. |
| `row` | For each width pair, [row.c](row.c) executes both loops on exact-sized arrays with a symbolic row index, checks all accessed bounds and requires the exit cursor to satisfy `i+j=n`. | [AppendLoop](AppendLoop.lean) tracks the fixed low prefix and result in the complete scan. |
| `finish` | Copies the `n`-byte result to the destination, preserves any remaining capacity and zeroes the entire local output array. | [AppendLoop](AppendLoop.lean) identifies the returned list with the [existing byte accumulator](../../../assurance/codec/Buffer.lean). |
| `inject`, `bit` | Doubling, inserting the next bit, comparison, conditional subtraction and quotient update. The reference derives the decision from the subtraction borrow and checks every output limb. The bit index ranges from 1 through 8 in the C countdown. | [Remainder](Remainder.lean) proves bit insertion is addition and that one conditional subtraction suffices. It uses [LimbScan](../limbs/LimbScan.lean) for the addition, subtraction and final borrow equations. |
| `slot`, `byte` | At one slot, all eight transitions together agree with the forward bit scan for arbitrary initial words and byte. Separately, with arbitrary legal byte index and length, the real inner loop stores the quotient byte and preserves every other byte. | [PopLoop](PopLoop.lean) gives the bit bounds, the input prefix invariant and exact division for the whole array. |
| `clear` | Checks the zero initialization of the remainder and the two final scratch clears. | [PopLoop](PopLoop.lean) proves the initial all-zero limb register represents zero. |

In row `i` of append, the lowest `i` bytes are final. At column `j`, the low `i+j` bytes remain fixed for the rest of that row. The next destination is physical index `n-1-i-j`. The original accumulator is read throughout. Once the multiplier is exhausted the remaining columns only propagate carry. At each pop byte, the preceding bytes are completed quotient bytes and the remaining suffix is the original dividend. After `k` bits of that byte, the partial quotient is below `2^k` and the remainder is below `b`. Thus the next bit starts with `q < 128` and the final byte fits.

## Use in messages and ciphertexts

[CallModel.lean](CallModel.lean) connects the indexed helpers to the [packet specification](../../../assurance/standalone/Bridge.lean).

* `square_bound` checks the message limit obtained by right-aligning `b` and appending zero. `chosen_message` proves that every correctly sized byte array below that limit encodes a pair of legal digits. Popping that byte array yields the right-aligned first digit and the second digit's complete limb array.
* `packet_bytes` checks the three successive appends to the masked salt. `reads_packet` follows the three pops in reverse order. `parser_eq` identifies the result for every input byte array, including wrong lengths, excess salt, and sender rejection, given an external validation predicate.
* `dimension_codec` instantiates the public dimensions and canonical radix array to prove equality of the resulting codec with the specification. `indexed_agreement` and `indexed_acceptance` then give the model's honest decapsulation and exact re-encryption acceptance results. These use the [action interface](../../../assurance/standalone/Chord.lean), a validator that accepts every honest sender, deterministic functions for message-dependent coins and keys, and the explicit size hypotheses.

[Salt.lean](Salt.lean) removes the supplied-salt assumption at the codec boundary. `salt_written` computes the low `s` bits of an arbitrary input tape using the C byte count, right alignment and shifted 255 mask. `written_packet` composes that result with all three appends. `bad_exact` proves that OR-ing the prefix bytes and the shifted partial byte gives zero exactly when the quotient is below `2^s`. It includes byte-aligned salts and proves the OR accumulator stays below 256. `salt_parser` composes that test, all three full-width pops and the sender predicate on arbitrary input. `concrete_salt` checks the required public size bounds on each profile.

The caller models start with the supplied tape, chosen bytes and validation predicate. They assume the caller has implemented those inputs and the specified control flow correctly. They make no claim about the probability of successful sampling, action failure or validation failure.

## Evidence and limits

The [Lean record](CHECKS.txt) covers 78 local theorems, 33 definitions and two structures. The C replay completed **85 CBMC invocations with 4,473 successful property instances**.

| Manifest | Full CBMC reports | Runs | Property instances |
|---|---|---:|---:|
| [Setup, columns, bit and byte scans, final copies and clears](results/checks.tsv) | [properties.txt](results/properties.txt) | 69 | 4,377 |
| [Complete append rows](results/rows.tsv) | [rows.txt](results/rows.txt) | 16 | 96 |

The complete row uses bytes, unsigned int and size_t. It contains no limb operations, so its replay covers the two distinct ABI layouts. The other checks cover all three combinations of ABI and limb width. A star in a width column marks a driver without a fixed profile parameter. The checked little-endian layouts are x86-64 LP64 with 32-bit limbs, i386 ILP32 with 16-bit limbs, and x86-64 LP64 with 16-bit limbs. All have 8-bit bytes, 16-bit unsigned short and 32-bit unsigned int. The runners enable unwinding assertions, bounds, pointer, pointer-overflow, signed-overflow, division and shift checks. Some limb arithmetic wraps intentionally in unsigned long. The byte stages check their specific arithmetic bounds.

[Frama-C Eva](results/i386.tsv) also analyzed both intact helpers under the x86_32 machine model on all four profiles, at both message and packet lengths. Eight analyses produced zero runtime alarms and 44 validated precondition instances. The [report](results/i386.txt) retains the diagnostic text with trailing whitespace stripped. Eva reports unsupported ACSL logic terms for `memset` and `memcmp` in the standard library specifications. These runs give evidence for the modeled runtime checks under the [driver](eva.c) assumptions. They do not prove the bytewise result of a library call. The [earlier Eva runs](../eva/README.md) cover the two LP64 configurations for the three full profiles.

The analysis drivers use CBMC and Eva extensions, separate from the C90 build. They assume separate live objects of the stated sizes. A symbolic allocation represents an arbitrary byte array of the specified length. Nine-bit choices cover every legal index up to 497. The [limb package](../limbs/README.md) separately checks the packed operations underlying the bit driver, which shares the primitive word scans with the source. These are compositional checks. CBMC checks the steps and selected complete inner loops. Lean composes the recurrences over all the required lengths. The CBMC functional checks never unroll every row of a 498-byte accumulator in a single run. The evidence assumes the C to Lean mapping, valid context initialization, the analyzer models and the toolchain. It gives no proof of compiler preservation, erasure after compilation, timing behavior or cryptographic security.

[fixtures.c](fixtures.c) builds the two intact helpers with strict C90 diagnostics. A separate integer oracle reconstructs the radix from the profile's prime range. It compares all bytes of the appended value and the quotient and remainder of both the original and the appended value. For each of the eight width pairs it replays 128 records at each of the two host limb widths. Of 2,048 record executions, 1,006 exceed the accumulator capacity and 256 have `v ≥ b`. These counts include both host builds. Each record also checks guard bytes around the live buffer. These are deterministic examples.

## Replay

Run from this directory. The Lean replay uses Lean 4.19.0 and Python 3.10 or later. It builds its local imports in a fresh directory, treats warnings as errors, and checks every local declaration's axiom report against `propext`, `Classical.choice` and `Quot.sound`.

```sh
sh check-lean.sh > /tmp/chord-radix-lean.txt
diff -u CHECKS.txt /tmp/chord-radix-lean.txt
```

The C replay uses a C90 compiler, GNU timeout, CBMC 6.11.0, Z3 4.13.3 on PATH, Linux x86-64 and i386 headers, and Frama-C Eva 25.0-beta (Manganese). Set `FRAMAC` to an alternative launcher if needed. The recorded Eva launcher loads Server, Eva, Callgraph, Inout, From and Scope in that order. The Python drivers import the shared options from [the limb driver](../limbs/check-c.py). Set `CC`, `CBMC` or `I386_HEADERS` if needed. The last points to the include directory with the i386 glibc stubs. The solver runs serially with `SECONDS_PER_CASE=1200` and `MEMORY_KB=3300000` by default. The memory limit is per process in KiB.

```sh
out=$(mktemp -d)
python3 -IBS check-c.py "$out"
python3 -IBS check-row.py "$out"
python3 -IBS check-eva.py "$out"
sha256sum -c "$out/sources.sha256" "$out/rows.sha256" "$out/i386.sha256"
diff -ur results "$out"
```

Use `python3 -IBS check-c.py "$out" --native-only` for the host checks alone. Compiler version text and solver diagnostics may change across environments.
