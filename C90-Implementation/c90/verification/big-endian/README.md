# Big-endian C90 checks

The same byte transcripts were obtained on native little-endian x86-64 Linux
and on emulated big-endian s390x Linux. Both targets used LP64 and both limb
layouts. The complete exchanges here use the public tiny fixture only.
The full-size profiles exercise field arithmetic, parsing, sampling, framing
and API guards.

## Replay

From this directory run the following in a POSIX shell. Both scripts build
in fresh temporary directories and produce their records on standard output.

```sh
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sh check.sh > "$tmp/runtime"
sh verify.sh > "$tmp/model"
cmp RESULTS.txt "$tmp/runtime"
cmp CBMC.txt "$tmp/model"
```

The recorded run used Debian's native GCC 14.2.0, s390x GCC 14.2.0,
GNU binutils 2.44, s390x glibc 2.41, QEMU 10.0.13, Python 3.12.14
and CBMC 6.11.0. Use a little-endian LP64 host. On Debian 13 the cross
packages include `gcc-14-s390x-linux-gnu`, `libc6-dev-s390x-cross`,
`binutils-s390x-linux-gnu` and `qemu-user`. Install CBMC separately.
The scripts also use GNU coreutils, grep, sed, cmp and readelf. The Python
standard library supplies arbitrary-precision integers and SHAKE256 for the
test oracle. The library itself remains C90.

| Variable | Default command |
|---|---|
| `CC` | `cc` |
| `BE_CC` | `s390x-linux-gnu-gcc-14` |
| `BE_RUN` | `qemu-s390x` |
| `CBMC` | `cbmc` |

Use one executable name or path per variable. Version banners and source
hashes are part of the records. Changing a tool version can change the
record even when the comparisons pass.

## Execution evidence

[check.sh](check.sh) builds with `-std=c90 -pedantic-errors -Wall -Wextra
-Werror -O2`. Each cross binary is linked statically. Before emulation,
the script checks the ELF class, byte order, machine and absence of an
interpreter or dynamic segment. [driver.c](driver.c) checks byte order
again by reading an unsigned long through a byte pointer. The s390x
tests require unsigned plain char. The default configuration uses 33
32-bit limbs and `CH_SMALL` uses 65 16-bit limbs.

[reference.py](reference.py) builds two transcripts from the public profile
parameters, integer operations, SHAKE256 and the tiny example. The script
compares **every byte** against each C run. [RESULTS.txt](RESULTS.txt)
records the hashes of the inputs and both transcripts.

| Build | Bytes | Coverage |
|---|---:|---|
| Production tape amalgamation | 66,883 | Profiles 128, 192, 256 and exclusion of profile 0 |
| Separate sources with `CH_TEST_TINY` | 72,842 | Same full-size data, tiny arithmetic and exchanges, and additional wire tests on all four profiles |

The production amalgamation is regenerated and checked against the
repository file before compiling. The tiny-enabled driver includes
`tests/codec.c`, which includes the original `chord.c` so static functions
can be exercised. The three stand-alone API suites link a separately
compiled `chord.c`.

- For lengths 0 through 499, the driver checks the physical limb bytes,
  high-byte truncation or zero extension, and output guards with one-byte
  buffer offsets. It emits the low `min(length,129)` bytes common to both
  limb layouts after checking the whole result.
- Twelve SHAKE256 input lengths include 135, 136 and 137. Each output
  covers 280 bytes. Profile tests compare the integer modulus, public API
  and entropy sizes, conversions, arithmetic, and parameter derivation at
  steps 0, 1, 255, 256 and 335 for three coefficients.
- The additional wire tests parse and re-pack the archived ciphertexts
  and recompute each archived key hash from the fixture public key and
  message. A maximal-salt synthetic record checks packing, division,
  translation, folding, hash frames and exponent extraction. Its singular
  coefficient must be rejected. Sampling exercises exhaustion, acceptance
  on the 256th call and failure on that call.
- `tests/kat.c`, `checked/test.c` and `tape/test.c` run in `light` mode on
  both targets with both layouts. The driver also compares sender and
  recipient bytes for the original tiny exchange and the final-candidate
  tape exchange, including rejection and clearing on a changed ciphertext.
  `tests/check_tiny_field.c` tests all 419 residues and all 175,561 pairs
  in the tiny field with separate and aliased outputs.
- Eight negative controls run under QEMU. Each layout must detect a changed
  tiny shared-key byte in each of the three suites and a reversed byte
  writer in the driver. Each check requires the expected error status and
  diagnostic from an altered temporary copy.

## Bounded verification

[verify.sh](verify.sh) runs the `BE_PROOF` harness under CBMC's s390x LP64
model with unsigned plain char and explicit big-endian order. The harness
asserts word and pointer widths, limb sizes and the physical byte layout
of a witness value. It uses no assumptions to restrict profile values,
input bytes or limb values.

| Jobs per layout | Sources and obligations |
|---:|---|
| 2 | For every unsigned 32-bit profile, verify `ch_get_sizes` with valid and null destinations and both tape length queries, in production and with `CH_TEST_TINY`. |
| 22 | For each fixed length, verify `ch_read`, `ch_write`, the composition and output guards. Use arbitrary input bytes, then independently check the writer on an arbitrary limb array. |

The lengths are 0, 1, 2, 4, 32, 38, 52, 65, 66, 97, 98, 129, 130, 131,
132, 133, 194, 250, 258, 374, 498 and 499. They include the public-key
and modulus byte counts, both limb capacities and cases beyond each
capacity. The arrays are live and distinct, with one-byte offsets and
guard bytes in the harness. Bytes are interpreted as big-endian on the
wire. The least significant limb has index zero, and bytes within that
limb follow the target order.

[CBMC.txt](CBMC.txt) records 48 successful jobs and 5,332 reported
properties, counting repeated checks across jobs. Each uses unwind bound
505 with unwinding assertions, array bounds, pointer, pointer overflow,
signed overflow, division-by-zero and undefined-shift checks. Six negative
controls require CBMC counterexamples for shortened tape sizing, reversed
output and forced little-endian representation in each layout.

## Limits

These records depend on the compilers, system headers, C libraries, QEMU,
Python reference computations and CBMC's model. Emulation covers one
big-endian ABI. The bounded proofs cover the stated C functions and input
shapes. They do not prove whole-library memory safety, compiler correctness,
hardware timing, side-channel resistance or computational security.
Full-size private actions, exchanges and re-encryption are outside this run.
