# Initialized reads and values in SHAKE256 and the batch parameter

These proofs supplement the [base C contracts](../deductive/README.md) and the [Keccak equations and finite C comparisons](../keccak/README.md). The SHAKE checks retain the input and output loops and cover arbitrary admissible lengths, including empty input or output. The length quantification concerns valid live C spans on the selected machine. It does not imply that an object of every mathematical size exists.

## Replay

Run `sh check.sh` here for a fresh comparison. Run `sh check.sh --inventory` for the separate inspection of the supplied records and generated source hashes. An inventory run does not invoke a solver.

The reference tools are Python 3.11, Frama-C 25.0-beta (Manganese), WP with Qed and RTE, Why3 1.5.1, CVC4 1.8, Z3 4.13.3, CBMC 6.11.0, GCC and multilib headers. Set `FRAMAC_WP` to a Frama-C launcher if needed. Set `CBMC` to the model checker and `I386_HEADERS` to the i386 include directory on a split installation. The same setup works for the [sampler proofs](../sampler-wp/README.md). For example, from this directory run

```sh
mkdir -p /tmp/chord-inspect
python3 -IBS instrument.py /tmp/chord-inspect
sh check.sh --model lp64 --unit state --work /tmp/chord-proof
```

`--work` takes a new directory for the raw logs, WP inputs and JSON reports. `--model` and `--unit` are repeatable. `--record DIR` runs the provers and writes separate records for review. Each WP run requests all properties, including RTE checks and loop variants, with a single worker and caches disabled. The runner compares the exact sorted WP goal identifiers and retains additional typed memory-model requirements. Wall times, temporary paths and the choice among successful provers are excluded. Positive CBMC cases require a successful exit, zero failed checks, explicit unwinding assertions and a matching property count. Each negative control must fail exactly the designated width assertion.

## Proof units

The [records](results/) contain 2,919 valid WP obligations across the machine-model runs, including 466 generated RTE initialization checks. They also contain 2,710 successful CBMC properties across 17 runs. The 3 additional wrong-length controls were rejected, as required. Counts include repeated checks on different models.

| Model | State WP | Frame WP | Schedule WP | CBMC |
|---|---:|---:|---:|---:|
| `lp64` | 403 | 306 | 162 | 914 |
| `ilp32` | 403 | 306 | 162 | 914 |
| `short` | shared | 306 | shared | 882 |
| `int16` | 403 | 306 | 162 | n/a |

`lp64` and `ilp32` use the Frama-C x86_64 and x86_32 machine descriptions, respectively. `short` uses LP64 with `CH_SMALL` for 16-bit field limbs. The SHAKE sources have no limb-mode dependency and share the LP64 state and schedule proofs. `int16` uses Frama-C's built-in x86_16 description. It has no corresponding CBMC run here.

### State and access checks

[The annotations](state.acsl) cover `shake.c`. The kernel inlines both aggregate helpers, `rotate` and `xor_lane`, in `permute`. This exposes the actual parameter and result copies to WP. The reads in the helper paths are considered at the call sites. Input lanes must be valid and initialized. The proof keeps those properties through 24 rounds. The column array has an initialized prefix while the code builds its five entries.

For the 25 scratch lanes, rank `5*x+y` writes destination `y+5*((2*x+3*y)%5)`. The generator supplies the inverse rank table. WP proves its range, checks all 25 cell equations and proves that a cell with the current rank has the destination of the actual write. The loop invariant states that all cells with smaller rank are already initialized. All 25 entries are therefore initialized at the start of the row mixing step. The stored hypotheses include separation of the writable state from the constant rotation offsets and round constants.

`half_at` returns an address in lane `i/8`, choosing the high half exactly when bit 2 of `i` is set. Its postconditions check validity, exact address and pointed-to initialization. Address calculation itself does not read the field. `absorb` preserves initialization and WP proves both word equations, including preservation of every other half and XOR of the byte shifted by `8*(i%4)` into the selected half.

For `ch_shake`, valid input bytes must be initialized. A writable output span suffices. Input consumption precedes output production. The result is initialized over the entire requested extent. The output prefix grows by one byte per loop step. The two length counters supply decreasing variants.

### Squeeze and absorption schedule

[The schedule](schedule.acsl) checks the source bodies of `ch_shake` and `half_at` again with [observer contracts](events.acsl) on `absorb` and `permute`. This run uses separate live input and output buffers. Observers are separate objects. The initial counter values are zero and the arbitrary input tape agrees with the given bytes. Three counters monitor consumption, the two padding events and permutation calls. A ghost variable records the count just before padding.

* At each message byte the index plus 136 times the completed block count must equal the bytes consumed. The absorption call must receive the corresponding byte. The suffix is 31 at the current position. The final padding value is 128 at position 135, including when those two positions coincide.
* The input phase makes exactly `floor(in_len/136)` permutation calls. The output phase makes exactly `ceil(out_len/136)` more, including zero when no output is requested. Both are proved using inequalities and the actual loop counters.
* The logical integer `probe` is arbitrary, with no restrictions or hypotheses on its value. When `0 <= probe < out_len`, let `k = probe % 136`. The resulting byte is from permutation number `floor(in_len/136)+1+floor(probe/136)`, lane `k/8`, half selected by bit 2 of `k`, shifted by `8*(k%4)` and truncated to a byte. The prefix invariant covers the fixed arbitrary position throughout the run.

This theorem is about calls and about extraction from the observed states. The two functions are specified by their effects on the monitors. Two unrestricted word observations indexed by call number and lane represent each returned lane. There are no hash axioms or asserted identities between different calls. The separate state run checks the implementation's initialized reads and the exact XOR updates. The schedule run does not equate its arbitrary observations to a FIPS 202 computation.

### Batch parameter

[The frame proof](frame.acsl) uses `ch_param` from `point.c` and checks the actual `ch_bits` body from `field.c` separately in the same unit. For a valid context it requires initialized word count, factor, modulus, Montgomery square and profile, a word count in `1..CH_LIMBS`, a nonzero low modulus limb and a highest modulus limb at most 255. It also requires an initialized input number and a writable result. WP treats the context pointer `c` by reference. In addition to its readable fields, WP requires a valid writable context object separated from the coefficient and the output allocation. The retained memory-model requirements also cover the helper calls. The width observation is disjoint from all three objects. These conditions restrict the allowed callers. In the action evaluator the coefficient comes from the current work object and the output is a separate local in `carriers`. The bit scan has termination variants and threshold invariants for the remaining word. It proves `1 <= bits <= 8*CH_PK_MAX` for the supplied modulus.

The call site is checked modularly. After the actual `ch_bits` definition, a proof-only macro redirects the call to an inlined observer that returns any initialized unsigned value in that proved interval. The caller checks the shape of the argument against the helper's preconditions and proves `1 <= len <= CH_PK_MAX`. This keeps the caller proof independent of the bit-scan loop. The link uses the helper's range theorem, the initialized-return semantics of C and the absence of writes by `ch_bits`. WP does not substitute the actual function body into the frame proof. The separate CBMC check below proves the exact bit count for arbitrary numbers.

The SHAKE input must be initialized and exactly `18+len` bytes. WP checks each byte of the 14-byte `Chord/pair/v1` literal including its zero terminator, two profile bytes, every serialized byte of the normalized input, and two step bytes. Each integer contributes its low 16 bits, high byte first. The whole digest is initialized before use. The top byte receives the stated mask with a shift from 1 through 8. All following bytes agree with the digest. The decoded number and the value supplied by setting 2 go to the comparison. The bit passed to selection must match that comparison, and each selected limb must reach the in-place Montgomery conversion. The returned limbs remain initialized and equal to the conversion output after clearing all three temporary objects.

[Parameter contracts](parameter.acsl) treat the field operations, comparison and SHAKE results as arbitrary observations of their respective calls. The comparison observation denotes a Boolean. The code in `point.c` calls an external serializer. In the proof unit its interface is a one-statement forwarding function. WP proves that calling the generic `emit_wire` contract preserves the 16 bytes preceding the payload and establishes the caller's payload conditions. This adapter does not implement serialization. Its contract indexes its initialized range by the positions `16 <= j < 16+len` of the payload, so the destination is `out[j-16]`. The observer symbols have no axioms. The postconditions are conditional on helper initialization, footprints and the observed values. These checks do not replace the field arithmetic, input validation or SHAKE permutation proofs.

### Memory adapters and bit length

[The generator](instrument.py) checks unique insertion sites and reconstructs source bytes by reversing the instrumentation. The original C files are unchanged. Typed declarations stand in for the byte operations across object types. [The lane contracts](lanes.acsl) grant initialization after zero fill and bound the erase footprint. The byte-specialized `wipe_bytes` uses the original body with a typed pointer parameter. The frame uses a typed prefix copy and separate byte and number clearing contracts.

[The CBMC harness](objects.c) uses the source definitions of `wipe`, `ch_clear` and `ch_bits` directly. It checks zero fill for 25 state lanes and clearing for a scalar lane, five scratch lanes and 25 state lanes. It checks copying an arbitrary 14-byte prefix with preservation of all other frame bytes and checks all resulting limb and byte values after clearing a number, a frame and a digest. The memory library operations rely on CBMC's model. The observed erasures concern the modeled objects, with no claim about registers, spilled copies, physical memory or optimization.

The width case chooses an arbitrary complete number and an arbitrary bit position. Every position at or above the returned bit count is clear. If the count is positive, the preceding position is set. Together with the capacity bound this characterizes the bit length, including zero. The two width and mask statements are compared directly with `point.c` before the run. For each positive count, the byte width is minimal and masking any supplied byte yields its residue modulo `2^((bits-1)%8)`.

### Direct production-width call checks

[The point harness](point-call.c) includes `field.c`, then calls the source `ch_param` through `point.c`. Only normalization, the XOF and the final Montgomery conversion are redirected. The actual `ch_bits`, `ch_write`, `ch_read`, `ch_set`, `ch_lt`, `ch_select` and `ch_clear` bodies run here. In particular there is no replacement for the bit count or the serializer in these CBMC cases. The caller uses separate context, coefficient and result objects.

The modulus may be any limb sequence with the indicated highest bit. The profile tag and bit width are fixed in each run. The step, coefficient, normalization result, all digest bytes and conversion output are arbitrary. Monitors check the three call boundaries in order. The expected serialization uses repeated remainder and division by 256. The expected digest transformation reduces the leading byte modulo a power of two, replaces the encodings of zero and one with two, and builds each limb by successive multiplication by 256 and addition. All converted output limbs must be returned and the coefficient must remain unchanged.

| Profile label | Modulus bits | SHAKE input bytes | Parameter bytes |
|---|---:|---:|---:|
| 128 | 520 | 83 | 65 |
| 192 | 777 | 116 | 98 |
| 256 | 1,030 | 147 | 129 |

These widths agree with the [action model](../action-links/README.md). In particular the 192 label uses a 98-byte coefficient in this frame. Using the 97-byte folded key width must fail a separate negative control on each CBMC model. The direct cases use standard unsigned wrap semantics for subtraction in the comparison and selection code. The other CBMC cases also request the extra unsigned-overflow diagnostic. Signed overflow, bounds, pointers, pointer overflow, shifts, division and the unwinding checks stay enabled throughout.

## Scope

All conclusions rely on the indicated machine models, ordinary single-threaded C execution, the memory and library models, the adequacy of the specifications and instrumentation, and the correctness of the verification tools. WP and CBMC are separate semantics. No checker composes them into an end-to-end compiler or C-to-Lean proof. The checks make no claim of timing independence, randomness quality, cryptographic hardness, ideal-hash behavior, claimed security level or production readiness.
