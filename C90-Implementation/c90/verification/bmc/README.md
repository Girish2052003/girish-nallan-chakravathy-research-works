# CBMC checks for SG-DIFRA Chord KEM v1 in C90

These new checks apply to the reconstructed source files identified in
[the input manifest](results/sources.sha256). The drivers include the
actual C files unchanged. They are separate from the C90 library and
use CBMC extensions for arbitrary inputs and a wider integer reference.

## Reproduce

For a quick consistency check, use `python3 -IBS audit.py` with Python 3.10+.
It checks the input digests and verifies that the target list, summary, and
individual success markers agree. It cannot authenticate the records or
replace a fresh solver run.

On Linux, use CBMC 6.11.0 with GCC preprocessing, matching i386 development
headers, GNU coreutils, and a POSIX shell. On Debian x86-64, installing
`libc6-dev-i386` and `gcc-multilib` supplies the extra headers. From here run

```sh
sh run.sh replay
diff -u results/sources.sha256 replay/sources.sha256
diff -u results/summary.txt replay/summary.txt
python3 -IBS audit.py replay
```

`CBMC` may name the absolute path to the solver. `I386_HEADERS` can name
an absolute path to unpacked Debian multilib headers containing
`gnu/stubs-32.h`. `C90` overrides the C source directory. Use a new output
directory for each run. Each invocation has a 300-second timeout and
a 1,900,000 KiB virtual memory limit by default. Override those limits
with `SECONDS_PER_CASE` and `MEMORY_KB`. Only one solver runs at a time.
An unsuccessful command or missing success marker stops the script.

## What was checked

The third column of [the target list](targets.txt) selects the models with completed checks. An omitted architecture remains open for that driver.

The [results summary](results/summary.txt) gives the architecture, driver,
unwinding bound and outcome. Each corresponding solver log records the
individual assertions. LP64 uses x86-64, 32-bit limbs and a 64-bit
`unsigned long`. ILP32 uses i386, `CH_SMALL`, 16-bit limbs and a 32-bit
`unsigned long`. Both models use little-endian storage and 8-bit bytes.
The wide test reference copies the contiguous low-limb-first array into
a bit vector. The driver asserts the required size.

The runner requests array bounds, pointer validity and pointer overflow,
signed arithmetic overflow, division by zero, defined shifts and unwinding
assertions. A successful driver discharges its modeled obligations for the
specified calls and assumptions. Unsigned wrap is part of the arithmetic.
Counts of individual CBMC properties include obligations in unreachable
branches. They are unsuitable as counts of executed paths or of independent
mathematical theorems.

| Driver | Scope |
|---|---|
| `configuration` | Width, limb count and storage assumptions for the selected model. |
| `sizes` | Return status and all four sizes for every unsigned production profile argument, including invalid profiles and null destination handling. |
| `absorb` | Injecting one arbitrary byte into an initially zero state at any of the 136 SHAKE256 rate positions. |
| `profileio` | Byte round trip and zero extension for every 65-, 97- and 129-byte input. |
| `serialization` | Full-capacity big-endian byte order and write/read round trip for every fixed-width integer. |
| `tapes` | Production size limits and extracting each nibble and subtracting eight from arbitrary secret-key and coin strings for the three profile dimensions. The driver supplies the specified dimensions directly. |
| `rotate` | Equality of the split-lane rotation to a single 64-bit rotate for all 64 distances and all input lanes. |
| `guards` | Disabled profile 0 with null API pointers, null sizes argument and two output helper guards. |
| `schedule` | The actual prefix function inside a driver that mirrors the round/batch loops for the three specified degree counts. It checks bounds and the exact batch count. It does not evaluate the group action. |
| `wordfield` | Modular addition, subtraction and in-place halving with one active limb, every odd modulus above 2 with two spare bits, and canonical inputs. |
| `bytes` | Selection, masking and clearing for 32-byte arrays with arbitrary input bytes and selector bits. |
| `wipebytes` | Full 498-byte output helper clearing. |
| `tinyappend` | One actual base-210 digit append for every canonical digit and every accumulator below 256 × 210² in four bytes. |
| `tinymessage` | The complete two-byte message encoding for all 210² tiny digit pairs. |
| `tinypop` | Quotient and remainder by 210 in the actual pop operation using the identity 210q + r = x with 0 ≤ r < 210 for every two-byte input. |
| `shifts` | Each limb's first and last bit, one out-of-range bit request, and the bit lengths of 0, 1 and a highest-bit example. |
| `compare` | Big-endian borrow comparison against lexicographic order for arbitrary 258-byte strings. |
| `compareints` | Fixed-width comparison, zero detection and selection against independent limb comparisons. |
| `fieldbounds` | Safety checks on maximum-limb field arithmetic, including addition, subtraction, halving, small scaling and division, in-place Montgomery multiplication and the square-bound check. This driver makes no claim of algebraic equality. |
| `permutation` | Safety of one call to the SHAKE permutation on arbitrary lanes. |

## Assumptions and open obligations

These are source-level checks under CBMC's C, object, preprocessing and
library models. The drivers use valid, live objects with lengths as shown,
except for the explicit null/invalid guard cases. They directly initialize
the context fields used by each tested function. A whole-program proof would
also require proving that all production callers establish
these conditions, including any aliasing contracts. The tiny radix examples
use the indicated constants directly. They do not enable the test profile
in the production API.

This package does not establish a general field multiplication theorem,
the complete action and public validation, the probabilities of exhausting
the finite budgets, all public API paths, stack use, compiler preservation,
side-channel behavior, an executable refinement to Lean, or the security
of the KEM. The submitted results refer only to the listed drivers.

## Additional experiments

The source retains experimental drivers for full-width integer and modular
equations. Neither `integer_case` nor `field_case` completed within the
exploratory run limits. A joint 498-byte selection and masking check also
exceeded its initial time limit. Its smaller 32-byte variant and the
separate 498-byte clearing check have their own results above.

The following additional obligations have no completed proof in this package.

| Driver | Model | Status |
|---|---|---|
| `tinymul` | LP64 | No conclusion at the 36-second pilot limit |
| `tinymul` | ILP32 | No conclusion at the 36-second pilot limit |
| `wordpair` | LP64 | No conclusion at the 36-second pilot limit |
| `wordpair` | ILP32 | No conclusion at the 36-second pilot limit |
