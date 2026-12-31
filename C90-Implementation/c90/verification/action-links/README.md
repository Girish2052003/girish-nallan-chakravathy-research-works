# Private action from C90 call sites to the Chord equations

This directory checks the value computation in [action.c](../../action.c).
It builds on the public [abscissa](../abscissa), [Montgomery digit](../zmod),
[projective](../projective) and [schedule](../model) proofs. All theorems
and declarations here are verification material. The KEM library is unchanged.
The 25 local Lean files contain 177 dependency-report requests. The
[replay log](CHECKS.txt) also contains the reports from the imported
modules built during this check.

## What follows for a call

[ActionEnd.lean](ActionEnd.lean) proves `ch_act_exact` for every canonical,
full-capacity input array, every signed exponent vector in −8 through 7
and every function that returns the required number of digest bytes.
The initial vector is indexed by the context's degree list. The argument
`degree` is a mathematical accounting aid in an arbitrary abelian group.
It never affects a C decision.

* The modeled call executes 56 rounds, visiting the prescribed indices in
  order. The proof rebuilds every cofactor and suffix from the degree list.
* An event is ready when the kernel Z, kernel X and candidate denominator
  are all nonzero. The residual changes by one toward zero exactly when
  that index is ready and still pending.
* At exit each residual magnitude is its original magnitude minus the
  readiness count for that index, truncated at zero. Success is equivalent
  to every index having enough such events.
* On success the output is the padded Montgomery encoding of the final
  projective computation. On failure it is the all-zero array. There is a
  separate range rejection proof. For an invalid degree count the option
  `none` models the early return before the output store.

The `zero_action` theorem in [PointFeed.lean](PointFeed.lean) is a case
with no geometric or readiness premises. For an all-zero exponent
vector the modeled action always succeeds and returns the original
coefficient array for every field value and every permitted digest source.

The count and result theorems in [ActionProfiles.lean](ActionProfiles.lean)
specialize to all three layouts, using the public context certificates.
Each row holds for native 32-bit digits with 64-bit unsigned long, 16-bit
digits with 64-bit unsigned long, and 16-bit digits with 32-bit unsigned long.

| Profile label | Modulus bits | Visits | Batches | Parameter bytes per batch |
|---|---:|---:|---:|---:|
| 128 | 520 | 1,566 | 110 | 65 |
| 192 | 777 | 2,088 | 128 | 98 |
| 256 | 1,030 | 2,574 | 146 | 129 |

The parameter length is the ceiling of the modulus bit length divided by
eight. The 777-bit row takes **98** bytes in `ch_param`. The folded
public-key length in the wire format is a separate quantity.

## Concrete SHAKE input and layout agreement

[PointWrite.lean](PointWrite.lean) checks normalization from Montgomery
form and the reverse-indexed byte stores of `ch_write`.
[PointFeed.lean](PointFeed.lean) supplies the digest function used at
every modeled call. It builds the byte string `Chord/pair/v1` with its
terminating zero, two big-endian profile bytes, the full ordinary
coefficient and two big-endian step bytes. The step fits even under the
generic 336-batch bound. The proof checks that the coefficient can be
decoded exactly and the supported frame fits the 147-byte buffer.

`fixed_sponge_action` uses the split-word [SHAKE model](../keccak/Sponge.lean).
The proof reconstructs the plans separately from field coefficients,
a 64-bit sponge model and the binary digits of p−2. Both models compute
the digest from the changing coefficient and counter, without any random
oracle assumption. The C extraction pins the prefix, frame stores and
calls. The mapping from the Keccak C contract to the sponge remains part
of the verification boundary.

`layout_agreement` starts two supported layouts at the same field value,
signed vector and numeric profile, with identical degrees. It proves
equal readiness traces, residual vectors, return status and byte-for-byte
equality of the normalized ordinary result, including failure. This
comparison is about the modeled private action. It covers neither all
KEM packets nor the elapsed time of the compiled routines.

## How the proof fits together

| Files | Checked result |
|---|---|
| [ActionWords](ActionWords.lean), [ActionSource](ActionSource.lean), [Wiring](Wiring.lean) | Bitwise masks, padded word selections, scalar encodings, generated value operations and a denominator wiring check |
| [Quotient](Quotient.lean) | All kernel iterations, the two curve products, four image products, binary powering, both image stores and the projective curve update, including discarded candidates |
| [PrivateLadder](PrivateLadder.lean), [Slot](Slot.lean) | Private in-place scalar multiplication, sign choice, both stripping calls, quotient selection and signed residual store |
| [ActionFactors](ActionFactors.lean), [ActionVisits](ActionVisits.lean) | Exact divisions and a live fold over visits with the updated residual read at each index |
| [FinishCurve](FinishCurve.lean), [Orientation](Orientation.lean) | Inversion exponent, normalization, Legendre evaluation, zero-coefficient branch and carrier swap |
| [PointBytes](PointBytes.lean), [PointParam](PointParam.lean) | Big-endian read, top-byte mask, fallback to two and entry into Montgomery representation |
| [ActionBatch](ActionBatch.lean), [IndexPlan](IndexPlan.lean), [ActionRun](ActionRun.lean) | Composition of each batch through the final batch, exact agenda, parameter counter and recorded ready bits |
| [ActionEnd](ActionEnd.lean), [ActionProfiles](ActionProfiles.lean) | Return semantics, output array and nine supported contexts |

## Geometry and agreement with T4

[KernelGeometry.lean](KernelGeometry.lean) proves separation for the
actual list of the first half of the multiples of an odd-order point.
No two of these projective points have reciprocal abscissae. The proof
handles the equal-point case by doubling and the distinct-point case by
differential addition. A finite point killed by an odd prime has exactly
that order. The input hypotheses include an affine group chart, its
addition laws and the parameter ratio.

[SlotGeometry.lean](SlotGeometry.lean) specializes this to the live
suffix ladder. For a valid frame and a selected carrier killed by
the product of the current prime and the remaining suffix, a ready
event is equivalent to a nonzero suffix multiple. The candidate
denominator test then follows from the product and discriminant lemmas.

[Torsion.lean](Torsion.lean) and [Propagation.lean](Propagation.lean)
start from curve and twist charts of order p+1 and a valid initial
discriminant. They propagate the remaining product through the cofactor
and every visit. For each selected quotient they require an additive
map representing each transported carrier in a chart of the next frame.
No map is requested on a skipped step. Under these hypotheses all
multiplication flags are positive, the new discriminant remains a
nonsquare, and the final two carrier Z arrays are literally zero. The
last conclusion is `last_digits`. The additive maps remain hypotheses.

[DegreeLaw.lean](DegreeLaw.lean) and [PadBridge.lean](PadBridge.lean)
give a separate conditional bridge to [Chord.T4](../../../assurance/formal/Chord.lean).
Given an action with composition and twist, `Single` requires each
**selected** candidate coefficient on the executed path to represent
the action of the signed degree. Disabled updates, group accounting,
normalization and the signed public lifts are proved. `selected_success`
identifies every returned limb when the readiness count suffices.
`live_roundtrip` then proves that the four modeled array calls give equal
sender and receiver pads and restore the original message arrays.
It requires the two correctly represented public inputs, the message
representation, exponent bounds, selected-degree laws and readiness
counts for those four calls. The transport result above and the
signed-degree law have different conclusions. Both remain conditional.

The final `mixed_exchange` theorem in [PointFeed.lean](PointFeed.lean)
puts those action requirements on the field-and-sponge reference path.
The sender and receiver may use different layouts for that field. Their
pads agree under a proved change of radix, the translated pair represents
the specified mathematical sum, and applying the receiver pad after the
same radix change restores the original two message components. The
change of radix acts on full arrays and does not model packet parsing.

## Correspondence with the source

[source.py](source.py) parses the C with pycparser, the neighboring
abscissa frontend and minimal headers for three word configurations.
It lowers supported arithmetic, masked choices and stores into
[ActionSource.lean](ActionSource.lean). Each aliased destination reads
the old inputs before the new binding. Loop shapes, guards and the
signed update are checked against reviewed control templates.
[Reviewed.sha256](Reviewed.sha256) pins normalized ASTs of 23 functions
per configuration. `python3 -IB source.py --review` displays the hashes
for inspection. Updating a hash requires reviewing the source and
the corresponding value model.

The parser, preprocessor, header choices, lowering rules, handwritten
loop templates and mapping of helper contracts to C are trusted. These
are functional refinement proofs of the emitted and composed models.
No verified C semantics frontend, compiled-code refinement or trace
noninterference theorem is supplied here. Assumptions include the stated
word widths, initialized contexts, array sizes, nonoverlap of distinct
live objects and the specified in-place calls. The zeroization calls and
the physical memory model are outside the Lean value semantics.

[controls.py](controls.py) changes in-memory syntax trees. It checks that
55 rounds, a reversed residual update, an extra kernel iteration and a
changed byte mask are rejected. Altering the selected denominator,
overwriting the saved swap input or changing the image subtraction
must change the translation. A second Lean run imports the altered image
operation and requires the product proof to fail at the multiplication
argument. The source tree is left intact.

## C90 checks

[extract.py](extract.py) copies the original helper bodies from
[action.c](../../action.c) and [field.c](../../field.c) to a temporary
include. [calls.c](calls.c) supplies independent expectations for the
operators, operands, order, alias-sensitive updates and outputs. A single
arbitrary limb is observed per execution for vector equalities. Because
the index ranges over the full allocated array and does not influence
the computation, the checks cover every position. Tests involving
`ch_zero` read the entire array. Field oracle replies are unconstrained
full-length arrays, with each expected result reused by the corresponding
helper. A separate proof obligation is required to show that a real helper
meets its arithmetic contract.

| CBMC case | Scope |
|---|---|
| `ratio` | Actual powering loop for every degree from 1 through 911, counting the two formal exponents separately and checking exponent arithmetic |
| `curve` | Actual start and finish bodies, normalization order, in-place operands and both inversion statuses |
| `pair` | Both doubling and differential addition bodies. Doubling may overwrite its input |
| `quotient` | Initialization, an arbitrary legal row of the kernel loop for odd degrees from 3 through 911, conditional doubling or differential call and final curve and carrier updates |
| `carriers` | Actual pairing body, zero-coefficient handling, the parameter call and all three Legendre results |
| `slot` | Entire slot for every signed char and every degree from 3 through 911, including three multiply calls and one quotient. Selection, scalar stores and zero tests use the C bodies |
| `ladder` | Zero-length exit and an arbitrary bit step with length through 1,056, initialization, in-place or separate output, register choices, exceptional bases and returned status |

For the two loop cuts the extractor checks a byte-for-byte reconstruction
after reversing the edits. The harness asserts the initialized registers,
substitutes arbitrary loop-head registers and verifies a single transition.
The exit code then runs on the resulting registers. The cut permits
unreachable register states. The Lean proofs handle induction and the
relationships between successive calls. The C harness alone supplies no
whole-loop induction theorem.

[CBMC.txt](CBMC.txt) records 21 successful cases and 5,550 reported
properties in total. The count includes automatic instrumentation and
repeated properties across the three data layouts.

CBMC uses bounds, pointer, pointer-overflow, division, signed-overflow,
shift and unwinding checks. The `pair` and `quotient` cases use the Z3
array backend. A negative replay replaces one addition in the doubling
formula with subtraction in a temporary include and requires the precise
operator assertion to fail. The checks do not determine elapsed time,
machine-code leakage or full-program memory safety.

## Replay

From the repository's `C90-Implementation` directory, with Lean 4.19.0,
Lake, the pinned Mathlib dependencies in `assurance/formal`, Python 3
with pycparser 3.00, a C90-capable compiler, sha256sum, CBMC 6.11.0,
Z3 4.13.3 and the 32-bit C headers available, run

```sh
v=c90/verification/action-links
sh "$v/check.sh" > /tmp/chord-action-lean.txt
cmp /tmp/chord-action-lean.txt "$v/CHECKS.txt"
sh "$v/check-c.sh" > /tmp/chord-action-c.txt
cmp /tmp/chord-action-c.txt "$v/CBMC.txt"
```

`ACTION_LAKE_DIR` can select an existing Lake workspace with matching
`lean-toolchain`, `lakefile.toml` and `lake-manifest.json`. The replay
compares those files, regenerates the source translations and builds
the local Lean modules from scratch in a temporary directory with one
worker and warnings treated as errors. `CBMC` may select the binary
and `I386_HEADERS` may point to a separate 32-bit header directory.
The C harness is checked for strict C90 syntax on the host. The three
data layouts in the matrix are selected by CBMC.

The profile labels express research targets. These proofs establish
conditional functional results and specific source-level properties.
They supply no proof of guaranteed completion for every legal input,
unconditional cryptographic security, constant time or production readiness.
