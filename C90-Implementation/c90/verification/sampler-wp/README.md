# C90 sampler, key selection and public API decisions

Run all four suites from this directory using the commands below. The first runs the solvers. The second checks the records and hashes alone.

    sh check-all.sh
    sh check-all.sh --inventory

| Record | WP goals per build | All three builds |
| --- | ---: | ---: |
| [Sampler and selectors](RESULTS.txt) | 485 | 1,455 |
| [Decapsulation](RECEIVER.txt) | 154 | 462 |
| [Encapsulation and parser](ROUTING.txt) | 131 + 94 | 675 |
| [Key generation](KEYGEN.txt) | 228 | 684 |
| **Total WP goal instances** | **1,092** | **3,276** |

The sampler suite also runs CBMC and the routing suite checks one separate bit-vector identity. Each proof has an explicit local interface. The counts measure repeated, scoped verification obligations, including compiler-generated checks.

## Sampler and byte operations

These are source-level proofs for selected functions in [chord.c](../../chord.c). Keep the claims local to the contracts. They concern what the C code computes for each input and response sequence. They do not predict how likely a given sequence is, or certify secrecy, timing, compiled instructions or the security of a KEM.

### What was checked

Each row runs once on each of Frama-C's x86_64 and x86_32 machine models with the default limb configuration, and on x86_64 with CH_SMALL. The CBMC runs use the matching LP64 and ILP32 settings. LP64-small still has a 32-bit unsigned int and a 64-bit unsigned long. No model here has a 16-bit int.

| Unit | Claims and scope | Instances per build |
| --- | --- | ---: |
| WP init | Initialized reads in the annotated sampler, comparison and masked copy paths, plus initialization of both output limb arrays on a return other than CH_RANDOM | 214 |
| WP volatile | Frames, access checks and variants of pick and keep even with arbitrary volatile observations | 26 |
| WP selection | Strict byte-string order for below, exact masked replacement for pick, preservation or clearing for keep | 66 |
| WP sampler | Both original loops, callback and status logic, byte selection, helper arguments, result handoff and erasure calls | 179 |
| CBMC scalar | Byte identities and calls to the actual masked operations and comparison on arbitrary bytes and incoming bit | 67 |
| CBMC exponent | Full exponent array compared with an independent forward bit-window specification, for two input forms and four profiles | 8 × 56 |

The [normalized record](RESULTS.txt) comprises 1,455 WP instances and 1,545 CBMC property instances in 27 positive runs. The count includes repetitions across builds, frame, loop, call, compiler-generated and runtime-error obligations. For two additional negative controls the checker changes only its temporary source, replacing the subtraction in the mask with addition, or translating the extracted digit by minus seven. Each must fail a harness assertion.

### Exact selection rule

Let the bound be the output of the append call, interpreted as a big-endian byte string of length n. The preconditions allow 1 through 129 public bytes and any message length from that count through 258. The mask is the smallest of 0, 1, 3, 7, 15, 31, 63, 127 and 255 greater than or equal to the first bound byte. The mask applies to byte zero of each successful row.

* A zero response at any position stops at the **first failed call**, including when a previous row qualified. The function returns CH_RANDOM without calling pop. The callback may have partially filled the failed row.
* Otherwise exactly 256 calls complete. Among the masked rows strictly less than the bound in lexicographic order, the first is passed to the decoder. The result is 1. If no row qualifies, the function passes all zeroes and returns 0.
* The proof checks that the leading bytes were zeroed before appending, the suffix receives the encoding of the context half, and the appended value is zero. It checks which bytes reach pop and that the quotient suffix goes to ch_read for x, while the pop output goes to y. Both complete local candidate buffers are zero at each return under the clear contract.

[contracts.acsl](contracts.acsl) gives the provider an arbitrary sequence of responses and bytes. The logic symbols in Schedule have no defining axioms. The cursor counts calls. The decoder records the active bytes it receives. The ghost variable first uses 256 as an empty sentinel. These observations exist only in the proof. Loop invariants establish the prefix property, including failure, and a decreasing variant for each loop. The lemmas winner and witness_at relate the actual comparator interface to the abstract row predicate. WP checks both lemmas.

### Boundaries between proofs

* [extract.py](extract.py) takes the exact bodies from the library, locates each annotation by a unique anchor, and checks that removing the inserted text restores the original bytes. Generated units include the library types and the actual C statements. Callback, clear, memory and arithmetic contracts are explicit. The specialized byte-buffer clear and memset declarations describe only the calls made here. Caller storage, instrumentation and helper effects must respect the typed memory model, validity, frame and separation requirements. Callback state is abstracted by the response sequence and cursor. The provider may not change caller objects outside that model.
* WP checks calls to the named provider using the calls clause and the function pointer equality precondition. Manganese cannot discharge the separate RTE valid_function primitive, so only sampler and init use -rte-no-pointer-call. The other RTE obligations remain enabled. The normalized record includes the warning summaries for opaque void pointers and memory-model hypotheses. The kernel inlines below for [initialization.acsl](initialization.acsl) so it can track initialized values across the comparison. The indirect callback stays contractual. Successful responses must initialize the active range. Input sizes and half limbs must already be initialized.
* The selection proof covers positive lengths through 498, bit inputs and the specified valid regions. Distinct storage is required for pick. Its scalar byte rules are explicit WP preconditions. [bits.c](bits.c) checks their C counterparts over arbitrary bytes and both bit choices via CBMC, including an incoming borrow supplied through a second byte. The connection between the two tools is a reviewed correspondence, without a shared proof kernel. Functional and initialization checks use -wp-no-volatile for the locally assigned mask and presume no external changes. A separate -wp-volatile run retains access, frame and termination goals for arbitrary observations.
* The exponent harness fixes the dimension, tape sizes and salt widths for the tiny, 128, 192 and 256 profiles. It quantifies over complete secret and expanded byte arrays, including unused bits. It reads two-byte windows from the most significant end, discards leading alignment and trailing salt bits and checks every output in the range from −8 to 7, the unused output suffix and the unchanged input. Profile initialization is outside this harness. CBMC runs with an unwind limit of 180 and unwinding assertions, bounds, pointers, signed overflow, division and shift checks.
* The helper contracts in the sampler track byte and limb flow. The numerical meaning of append, pop and the field codecs, the actual randomness source and physical erasure require separate evidence. No combined theorem connects these proofs to Lean, machine code or an adversarial security game.

### Reproduce the sampler proof

From this directory, use Python 3.9 or later, GCC, Frama-C 25.0-beta (Manganese) with WP and Why3 1.5.1 configured for CVC4 1.8, and CBMC 6.11.0. Provide 32-bit development headers for the ILP32 run. If needed, set I386_HEADERS to a directory containing the i386 multilib headers. The executables can be set with FRAMAC_WP, CC and CBMC. Each variable takes a path, with no shell options.

    sh check.sh
    python3 -IBS run.py --inventory

The first command regenerates in a temporary directory, runs the solvers without the WP cache and compares the complete normalized result against the checked-in record. The second command validates source and generated-file hashes, counts and record structure **without invoking solvers**. To inspect generated code use an empty directory as the argument to python3 -IBS extract.py. To print a freshly verified proposed record without updating files, run python3 -IBS run.py --emit. A timeout is a failed replay.

## Public entry points and the parser

The following additional WP runs cover the C90 decisions for nonempty disjoint, live, non-null caller buffers through the published maxima. They quantify over successful and failed initialization, in-range correct and incorrect lengths, symbolic helper outcomes and symbolic output bytes. Initialization success provides the bounded dimensions in each contract. For callers that supply a random source, the model fixes the function pointer to a contracted provider with arbitrary responses. An unsupported profile leaves outputs unchanged. After initialization, each output of the expected size is cleared before subsequent error checks. An output of a different size retains its prior contents. On success, the proof compares **every active byte** with the corresponding helper or selected tape output. On every subsequent failure, each correctly sized output is zero.

### Encapsulation

[sender.acsl](sender.acsl) and [routing.py](routing.py) take the provider schedule, counters and postconditions directly from the sampler proof. The actual ch_encaps body checks length, zero, order and public-key validity results before sampling. The proof covers all four outcomes after those checks.

| Condition after public input validation | Status |
| --- | --- |
| First failed callback at any draw | CH_RANDOM |
| All calls succeeded and no row qualified | CH_RETRY |
| A row qualified and encryption failed | CH_INTERNAL |
| A row qualified and encryption succeeded | CH_OK |

The random-error equivalence records the number of calls, a nonzero response for every preceding row and a zero response at the first failed call. When the sampler is reached and returns without a random error, all 256 calls succeeded. The data handed to encryption are the two symbolic limb arrays from the decoder. The result does not imply that a real provider has public, independent or unbiased responses.

### Decapsulation

[receiver.acsl](receiver.acsl) and [receiver.py](receiver.py) prove equality with a decision rule over arbitrary helper outputs. The exact priority is as follows.

1. An unsupported profile or a key or secret length mismatch gives CH_INVALID.
2. A ciphertext length mismatch or a parser failure gives CH_REJECT.
3. For an odd dimension, a nonzero high secret nibble is invalid. A zero base result following a successful base action is also invalid. Either gives CH_INVALID.
4. Any base, pad or re-encryption failure on the remaining path gives CH_INTERNAL.
5. The remaining result is CH_OK exactly when the received ciphertext equals the reconstructed bytes at **all** active positions. Otherwise it is CH_REJECT.

The original XOR and OR loop carries an equivalence between a zero accumulator and prefix equality. The return arithmetic is checked with the actual casts, bit operations and signed-overflow obligations. A successful decapsulation returns the key bytes from the same re-encryption. With a supported profile and the expected key width, the key buffer holds zeroes on every error path.

### Wire parsing

[parser.acsl](parser.acsl) checks unpack separately. Three symbolic divisions must consume the copied wire bytes and then each preceding quotient, in order. The first, second and third remainders go to y, x and the peer value. The proof checks the peer passed for Montgomery conversion and the converted value passed to validation. For positive salt widths through the bit length of the wire, validation occurs exactly when the third quotient fits the salt field. This requires a zero high prefix and, for a partial byte, no set bits above the permitted width. The Boolean parser result is true exactly when the range and validation checks both succeed. [salt-byte.smt2](salt-byte.smt2) independently checks the promoted nonnegative byte shift against the strict power-of-two limit for every remainder from one through seven. Replacing the strict limit by an inclusive limit must give a satisfiable mismatch.

### Key generation

[keygen.acsl](keygen.acsl) follows both provider attempts and the matching raw secret, exponent array, action output and encoded public bytes. For an odd dimension the high nibble of the first secret byte is masked before extracting exponents. The first successful, nonzero candidate is retained. An arithmetic failure before that choice remains terminal even if a later candidate would have qualified. A later dummy action failure leaves a prior valid choice unchanged. A failed provider call on either attempt overrides all arithmetic outcomes and gives CH_RANDOM, including after a valid first choice. With two successful provider calls the remaining alternatives are CH_INTERNAL for an arithmetic failure before a choice, CH_RETRY for two successful zero actions, and CH_OK with the selected pair otherwise.

### Assumptions of the API proofs

* Helper outputs are symbolic values tied to the appropriate call or attempt. These proofs establish decisions and data flow under explicit frame, validity and result contracts. The field, action, hash, equality-to-zero, ordering, public-key test, profile initialization and wire arithmetic are separate obligations. In particular the unpack proof reasons about the three supplied division outputs. It does not derive those values from integer division here. The receiver proof treats the parser result as an input to its decision rule.
* ch_clear is specialized by pointer type at its call sites. Temporary work structures receive a name preserving their original member declarations. The wipe contract for a work structure allows changes to that structure and makes no erasure claim. Byte-buffer clearing requires the separate zeroing contract. The parser copy uses a byte-specific declaration. The generators undo annotations and these adjustments and check the C statement bytes. No other function bodies are substituted inside the targets. Named helper contracts stand in for calls outside them. The keep and pick contracts agree with the verified selection unit and its byte assumptions.
* These runs use the same machine models and version requirements as the sampler. They include -wp-rte and -wp-check-memory-model. The provider call in key generation uses the same checked calls clause and RTE exception as the sampler. The normalized warnings include the typed-model separation assumptions for the additional counters and observations. No semantic correspondence between a model callback and a concrete provider, linked binary, pointer layout outside the tested ABIs, or physical timing or erasure is inferred.

Use these commands for fresh replay and for record-only checking. In addition to the WP solver setup, the routing check uses the CVC4 1.8 command line executable, configurable through CVC4.

    sh check-receiver.sh
    sh check-routing.sh
    sh check-keygen.sh

    python3 -IBS receiver.py --inventory
    python3 -IBS routing.py --inventory
    python3 -IBS keygen.py --inventory
