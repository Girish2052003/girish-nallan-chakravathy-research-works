# Initialized reads in the Chord C90 codecs

This package checks when the [C90 packet code](../../chord.c) can safely read
a byte or limb and which outputs are initialized on return. It follows both
nested loops in `pop`, all three loops in `append`, the calls that assemble
the ciphertext in `encrypt`, and the three divisions in `unpack`. The checks
are modular. The action, validation and SHAKE interfaces are explicit proof
assumptions.

## Results

WP discharged all 1,597 obligations in each of four machine
configurations. These 6,388 instances include 804 initialized-read
checks. The table gives counts for **one** machine configuration. The
read checks are a subset of the runtime checks. The total also includes
loop, frame, return-value and other obligations.

| Source | Total | Initialized reads | All runtime checks | Call preconditions |
|---|---:|---:|---:|---:|
| 11 packet functions | 1,242 | 128 | 173 | 680 |
| 8 field functions | 205 | 50 | 78 | 13 |
| 6 supporting functions | 148 | 23 | 37 | 8 |
| 2 integer lemmas | 2 | 0 | 0 | 0 |
| **Per configuration** | **1,597** | **201** | **288** | **701** |

Each configuration also passed 60 CBMC properties for copies and member
layout and 13 for Boolean returns and digit arithmetic. The eight runs
covered 292 property instances. Both deliberately changed harnesses
failed their expected assertions. The [record](RESULTS.txt) retains
all 18 WP memory-model warnings per configuration. These state extra
caller obligations, including the context separation described below.

## Reproduce the checks

From this directory use the following commands.

```sh
sh check.sh
sh check.sh --inventory
```

The first command runs WP and CBMC without a WP result cache, then compares
the normalized output to [RESULTS.txt](RESULTS.txt). The second regenerates
the proof inputs and checks the source hashes, target lists, multiplicities
and summaries offline. Only the first command calls the provers and
recomputes the CBMC property digests.

The recorded tools are Python 3.12, GCC 14, Frama-C 25.0-beta (Manganese)
with RTE and WP, Why3 1.5.1 configured for CVC4 1.8 and Z3 4.13.3, and CBMC
6.11.0. Use Python 3.10 or later. Set `FRAMAC_WP`, `CBMC` and `CC` to an
executable name or path per tool if the defaults `frama-c`, `cbmc` and
`cc` are unavailable. The 32-bit preprocessor needs multilib headers. On
x86-64 Linux, `I386_HEADERS` can point at the multilib include directory
containing `gnu/stubs-32.h`. The runner uses one WP job at a time.

```sh
python3 -IBS extract.py wp
python3 -IBS extract.py bridge
sh check.sh --work /path/to/a/new/directory
```

The two generator commands print the annotated translation unit and the
separate CBMC harness. The last command retains solver logs and JSON reports
under a fresh directory. `--emit` prints a newly verified record for review
without replacing the published file.

## What the proof checks

All models require eight-bit bytes. CBMC checks the integer and limb
widths explicitly. Its final LP32 case shares the integer widths of
the WP x86-16 case. The tools can use different pointer models.

| Configuration | WP machine | CBMC model | Unsigned int bits | Limb count and bits |
|---|---|---|---:|---|
| ILP32 | x86_32 | i386 ILP32 | 32 | 65 × 16 |
| LP64-small | x86_64 with CH_SMALL | x86_64 LP64 with CH_SMALL | 32 | 65 × 16 |
| LP64 | x86_64 | x86_64 LP64 | 32 | 33 × 32 |
| int16 | x86_16 | i386 LP32 | 16 | 65 × 16 |

| C functions | Initialized data and range |
|---|---|
| `ch_set`, `ch_read`, `ch_write`, `ch_lt`, `add_words`, `sub_words`, `ch_iadd`, `ch_isub` | Limb reads, active scan ranges, public byte outputs and limb outputs in [field.c](../../field.c). |
| `append` | The context radix, new digit and both parts of the input accumulator start initialized. The proof checks initialization of the multiplier bytes, partial products, carry propagation and all returned accumulator bytes. It covers digit widths 1 through 129 and accumulators from the digit width through 498 bytes. |
| `pop` | Given an initialized byte array of length 1 through 498 and initialized radix limbs, the proof tracks the shifted remainder, subtraction, selected limbs and quotient byte. The whole quotient and every output limb are initialized. |
| `message`, `exponents` | The message buffer receives its active bytes. Every sampled nibble reads within the initialized tape and produces an initialized signed digit in the range from −8 to 7. |
| `fold`, `translate`, `base_action`, `apply_pad` | Both translation branches and pad coordinates use initialized inputs and leave initialized output limbs. The action contract covers both zero and one status for a ready context. |
| `hash` | All bytes sent to SHAKE are initialized. The output is initialized under the SHAKE contract. A disjoint initialized range remains initialized across the call. |
| `encrypt` | The salt copy and mask and three successive appends operate on initialized data. The active ciphertext and 32 key bytes are initialized on return, including the zero-status path. |
| `unpack` | The copied wire bytes feed the three divisions. The high-byte scan and optional partial-byte test read initialized bytes. The two body arrays and peer limbs are initialized even on parser rejection. |

In particular, the active lengths include the 128, 192 and 256 research
profiles. The higher-level context predicate `ready` from
[deductive/add.py](../deductive/add.py) covers those three profiles.
It includes the active prime bounds, dimensions and salt relation.
`ctx_init` in [helpers.acsl](helpers.acsl) requires initialized context
fields, active primes and complete constant limb arrays. The generator
expands these predicates at each use so WP can see the individual
field reads. The lower-level width contracts also admit smaller
lengths. The upper-level theorem uses the three standard research profiles
and excludes the optional tiny profile.

## Source correspondence and assumptions

[extract.py](extract.py) starts from the library sources and imports the
existing annotations from [deductive](../deductive). It checks that removing
the annotations and reversing each recorded change recovers the selected
C statement bytes. [helpers.acsl](helpers.acsl) and the generated unit
show all contracts, validity, frame and disjointness assumptions.

* Callers supply live, correctly sized and adequately separated objects as
  specified by the contracts. Inputs and constants start initialized over
  the required ranges. The WP option `-wp-ref-vars c` treats the context
  by reference. In addition to the stated read permissions, the proof
  requires `\valid(c)` and storage separate from the other operands,
  including the byte arrays identified by WP. The C functions retain
  their const-qualified context pointers. The normalized memory-model
  warnings in the record show these assumptions and the extra separation
  from the static hash prefix. WP checks their use at internal calls.
* WP 25 can lose a sibling's initialization history when a callee writes
  one member of a local work structure. The projection gives each member
  of the two `w` objects its own local variable and uses `-wp-unalias-vars`
  for these locals. Member types, array capacities and member accesses are
  preserved. Each whole-object clear at the end becomes a sequence of
  typed clears. This uses the disjointness of C structure members and
  the fact that helper contracts do not expose object layout or retain
  pointers across calls. CBMC checks adjacent member offsets against
  member sizes in the original work structures and the two-field pair.
* For four assignments of Boolean helper results the generator inserts
  an explicit `!= 0` so WP tracks the initialized scalar. CBMC checks
  this identity on both possible signed and unsigned result values.
  `ch_lt` and `base_action` have their Boolean return postconditions
  checked here. The corresponding `ch_act` postcondition is assumed.
* Byte-specific C90 loops stand in for the used forms of `memset` and
  `memcpy`. WP checks the zero and copy values, initialized ranges, loop
  bounds and frames of those loops. They rely on the standard non-overlap
  and byte-copy semantics of the library calls. The specialized writer
  retains the exact `ch_write` loop. Extra arguments identify the base
  and the already initialized region preceding a write. Extra hash
  arguments identify an empty range on the first call and the ciphertext
  on the final call. These arguments occur only in contracts inside the
  helpers. They preserve information across WP's initialization maps.
* Three aggregate assignments use the existing checked limb-copy loop.
  The [pair wrapper](pair.acsl) has its own WP proof that both member
  arrays have the specified initialized values. CBMC compares both
  single-number copies and the two-member assignment against ordinary C
  assignments on arbitrary initialized limb arrays.
  It checks every limb, including unchanged source limbs. It makes no
  representation claim about padding.
* The exponent loop uses the scalar `nibble` contract of the earlier
  deductive proof. CBMC checks the OR and shift bound for all admissible
  partial nibbles, bit values and intra-nibble positions. It also compares
  the original byte expression with the helper for every byte and shift
  position in that byte. WP handles the actual array index, shift safety,
  call preconditions and output array. Two integer bit lemmas are WP
  obligations within the same unit.
* The remaining field calls use contracts from
  [deductive/defined.py](../deductive/defined.py). This proof assumes
  `ch_act` writes every output limb for a ready context, including failure
  and the in-place case, and that `ch_valid` returns a Boolean within its
  read-only frame. It assumes `ch_shake` writes the requested initialized
  bytes and respects its frame. Typed clear declarations restrict writes
  to valid objects. There is no compiled-erasure claim.

WP checks loop invariants, loop variants, helper preconditions and
postconditions. `-wp-rte` and `-rte-initialized` add runtime obligations
including access bounds and initialization. These are the Manganese
default runtime checks plus initialization. In particular, WP does not
require all unsigned arithmetic to avoid C-defined modular wraparound.

The proof record counts repeated obligations across machine models.
The function columns count total instances, initialized-read checks,
all RTE checks and call preconditions. For example, `fold` has no
direct memory-read assertions. Its arguments are checked at the helper
calls where data crosses pointer boundaries.
The goal lines identify individual WP properties and their multiplicities
in the four configurations. CBMC uses a loop bound of 67 with unwinding
assertions, array bounds, pointer, signed and unsigned overflow, division
and shift checks. Two negative controls alter only
temporary harnesses. One copies the wrong member and the other replaces
bitwise OR with addition. Both must produce the expected mismatches.

These results depend on the source projections and verifier models.
They do not establish numerical equivalence to the [radix theorems](../radix),
initialization inside the external helpers, total library safety, compiled
timing, cryptographic security or a joint Lean and C proof. The
[sampler and routing proofs](../sampler-wp) cover complementary decisions
under their own helper contracts.
