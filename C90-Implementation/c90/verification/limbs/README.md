# Arithmetic and field verification

This directory connects the C90 arithmetic to a Lean 4 model of little-endian arrays. The central result is `mul_eq` in [Digits.lean](Digits.lean). Starting from a zero work array, it follows both in-place inner loops, all outer iterations, the low digit discarded each round and the final conditional subtraction. For the returned digit array $z$ it proves

$$
0 \le \operatorname{val}(z) < p,\qquad
B^n\operatorname{val}(z) \equiv
\operatorname{val}(x)\operatorname{val}(y) \pmod p.
$$

Here $B$ is the limb radix, $n$ is the active limb count and $U$ is the unsigned-long radix. The theorem requires good digits, matching positive lengths, $B^2\le U$, the stated width conditions, $2p\le B^n$, $f<B$, $(1+fp)\bmod B=0$ and $\operatorname{val}(y)<p$. The first input may use the entire active width. For the field interface both inputs are canonical.

[DigitPower.lean](DigitPower.lean) applies that result at **every** square and multiply. `inverse_digits` gives the zero status, zero result on zero, and identity after multiplying the inverse back by the encoded input. `character_digits` proves that the integer returned by the model is 0 for zero, 1 for a nonzero square, and −1 for a nonsquare. The proofs use the repository's [field certificates](../../../assurance/fields), Fermat's identity and the square criterion for these primes. [Comparison.lean](Comparison.lean) proves that the modeled public comparison accepts exactly when $x^2>4p$. Its inputs are full-capacity arrays with $4p<B^{\mathrm{cap}}$.

## What the two tools establish

CBMC executes C operations and checks the concrete source obligations below. Lean proves the arithmetic of the recurrence and its composition over arbitrary legal arrays. The correspondence between the C postconditions and the Lean definitions is a documented manual step. No C parser, compiler, or external SMT proof has been verified inside Lean.

| Source obligation | CBMC or exported evidence | Lean connection |
|---|---|---|
| Integer add/subtract | `plus`, `minus`, `carry`, `borrow` check the packed low result and outgoing bit separately. `wrappers` checks either output alias. | [LimbScan](LimbScan.lean) proves unsigned wrap gives the correct borrow bit for all digits, including $0-(B-1)-1$, then proves both complete scans. |
| Field add/subtract | `mask`, `reduction`, `fadd`, `fsub` check selection, zero padding and composition for all active words. The one-word runs add direct modular equations. | [Packed](Packed.lean), [Digits](Digits.lean) and [Arrays](Arrays.lean) derive canonical modular results for every supported length. |
| Field half | `half` checks the packed conditional sum followed by division by two, including in-place output, for canonical values and odd $2<p< B^n/4$. | [Scalar](Scalar.lean) proves the high-to-low scan. `array_half` gives the canonical half and its modular doubling identity. |
| Montgomery body | `round` checks one **whole** C outer iteration, for every index and arbitrary prior digits, against two independent out-of-place scans. `base`, `first`, `middle`, `second`, `last` also check the five blocks, including frames at arbitrary indices. | [Rows](Rows.lean) bounds the accumulator. [Round](Round.lean) proves the discarded digit is zero and the combined carries fit on valid executions. [Memory](Memory.lean) models the in-place index shifts. |
| Montgomery product | `multiplication` calls the complete C function with output aliasing the first input and checks safety, initialization and padding. | [Machine](Machine.lean), [Product](Product.lean) and [Digits](Digits.lean) compose all iterations. [Encoding](Encoding.lean) proves entry, exit, squaring and multiplication in Montgomery representation. |
| Bit scans and scalar arithmetic | `at` checks any unsigned index. `bits` checks the top bit, all higher positions and zero. `word`, `scale`, `divide`, `divhalf`, `scalar`, `compare` and `select` check the scalar helpers. | [Scalar](Scalar.lean) proves the long division and scaling laws. [PublicBits](PublicBits.lean) derives the exponents independently from full-capacity subtraction and the scan postconditions. |
| Initialization | `prelude` checks the exact C statements up to and including the Montgomery factor. `doubles` checks the two doubling alias patterns. Native checks compare all context constants and trace the last two loops. | [Doubling](Doubling.lean) derives $R$, $2R$ and $R^2$ modulo $p$ from the starting ordinary one. [Schedules](Schedules.lean) binds exported literal contexts to the certified primes and exact public exponent values. |
| Powers | [schedule.c](schedule.c) compiles the original power and return-code control with recording square and multiplication calls. | [Exponent](Exponent.lean), [Residues](Residues.lean), [Character](Character.lean), [Profile](Profile.lean) and [DigitPower](DigitPower.lean) connect the actual unsigned exponent values to digit-level powers. |
| Public square bound | `window` checks each row index separately over arbitrary digits and prior storage. `finish` compares the C tail with the full packed comparison. `validator` checks the intact function's safety and Boolean result. | [Schoolbook](Schoolbook.lean) proves the full 2N-digit indexed square. [Comparison](Comparison.lean) proves both descending comparisons, including equality. |

The adjacent [ZMod bridge](../zmod/README.md) connects these digit postconditions to the Lean specification of midpoint, folding and message translation.

## Checked layouts

| CBMC model | Limb bits | Unsigned long bits | Active counts for tiny, 128, 192, 256 | Capacity |
|---|---:|---:|---|---:|
| x86-64 LP64 | 32 | 64 | 1, 17, 25, 33 | 33 |
| i386 ILP32 | 16 | 32 | 1, 33, 49, 65 | 65 |
| x86-64 LP64 with CH_SMALL | 16 | 64 | 1, 33, 49, 65 | 65 |

All three models use little-endian 8-bit bytes, 32-bit unsigned int and 16-bit unsigned short. The packed CBMC readers use `memcpy` into an unsigned bit vector, with explicit size checks. The C library has no CBMC dependency. Some verification drivers use CBMC extensions and are separate from the portable C90 sources. The C90 fixtures and context exporters are compiled with pedantic errors and warnings treated as errors.

## Recorded checks

The serial replay completed **376 CBMC invocations with 24,062 successful property instances**. The [arithmetic manifest](results/checks.tsv) contains 352 invocations and 19,218 instances. The [initialization manifest](results/init.tsv) contains 24 invocations and 4,844 instances. The models include the test-only tiny context.

| Raw reports | Calls | Property instances |
|---|---:|---:|
| [LP64](results/1-LP64.txt) | 96 | 5,440 |
| [ILP32](results/2-ILP32.txt) | 128 | 6,889 |
| [LP64 with small limbs](results/3-LP64-small.txt) | 128 | 6,889 |
| [Initialization on all three layouts](results/init-properties.txt) | 24 | 4,844 |

The first three files concatenate to the original arithmetic solver log. [records.py](records.py) checks the source hashes, expected case list and property totals before splitting the report. The [native arithmetic](results/native.txt) and [native context](results/init-native.txt) outputs record the separate host runs.

## Replay

From this directory, Lean 4.19.0, Python 3.10 or later and a C90 compiler suffice for the core Lean replay. The script creates an isolated build, compiles the upstream field proofs and the Montgomery lemmas, re-exports the schedules, compares the generated file byte-for-byte, and checks every local theorem's axiom report. It also accepts a directory argument for retaining the generated Lean objects.

```sh
sh check-lean.sh > /tmp/limbs-lean.txt
diff -u CHECKS.txt /tmp/limbs-lean.txt
```

[CHECKS.txt](CHECKS.txt) records 136 local theorem checks. The only permitted foundational axioms are `propext`, `Classical.choice` and `Quot.sound`. Concrete arithmetic decisions use kernel reduction. The local model imports [Montgomery.lean](../arithmetic/Montgomery.lean) and the existing prime proofs.

The C replay uses CBMC 6.11.0, Z3 4.13.3, a Linux C preprocessor with both x86-64 and i386 headers, and GNU timeout. Set `CBMC` and `CC` if needed. If the i386 multilib headers are in a separate directory, set `I386_HEADERS` to the directory containing the i386 glibc stubs. The scripts run one solver at a time. Defaults are 1,200 seconds and 3,300,000 KiB of address space per process, configurable through `SECONDS_PER_CASE` and `MEMORY_KB`.

```sh
out=$(mktemp -d)
python3 -IBS check-c.py "$out"
python3 -IBS check-init.py "$out"
sha256sum -c "$out/sources.sha256"
sha256sum -c "$out/init.sha256"
python3 -IBS records.py "$out" "$out/split"
diff -ur results "$out/split"
```

Every run includes unwinding assertions, array bounds, pointer and pointer-overflow checks, signed overflow, division by zero and undefined shifts. Unsigned arithmetic intentionally wraps in masks, subtraction and the low-word inverse. The product and carry bounds that prohibit unwanted truncation are separate Lean obligations. The harnesses use live objects of the intended size. They do not model arbitrary forged C pointers, unrelated aliases, unbounded caller buffers or all C90 targets.

## Scope of the evidence

[extract.py](extract.py) pins the digest of [field.c](../../field.c), copies the C bodies and checks the control skeletons. A source change requires re-review of this boundary. The C recurrence checks use arbitrary data within the documented hypotheses. The host fixtures exercise deterministic examples and the C exporter records control, so neither substitutes for the universal Lean arguments. The proof of the complete multiplication equation uses induction over the per-round law. There is no single CBMC assertion of a whole 1,056-bit nonlinear product against a large integer oracle.

This package does not prove equivalence of compiled machine code to the C abstract machine, whole-KEM memory safety, constant-time behavior, the concrete isogeny action, or computational security. Counts of solver properties include repeated obligations at different widths and row indices and are not counts of independent security claims.
