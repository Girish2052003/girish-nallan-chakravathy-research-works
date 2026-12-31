# Connecting the prefilled tape to the two samplers

[CBMC 6.11.0](RESULTS.txt) checks one call at each production profile on LP64 and ILP32. It enters the public tape wrapper with exact declared lengths and sufficient live, disjoint backing storage. It follows the real checked wrapper, status combination, sampler loops, indirect call through `ch_rng`, the reader's conversion from `void *` and its `memcpy`. All three profiles fit in these `size_t` widths. For the 16-bit limit see the separate [initializer checks](../deductive/CONTEXT.txt).

## Which properties are checked

* Immediately before each copy, `observe` checks both spans, the exact source address `tape + i * width`, width, residual length and row number. The corresponding consumer must use the destination pointer and width from this draw before another copy. This covers the row supplied to `exponents` or `below`. Key generation can mask the high nibble and the sender can mask the leading byte before the consumer runs.
* Key generation reads exactly two rows even if the first was eligible or the action failed. Give each action an arbitrary Boolean result and an arbitrary nonzero test. The wrapper succeeds exactly when the first action works and either its output is nonzero or the second works with a nonzero output. A later dummy failure preserves the earlier success status. This monitor does not compare the selected key bytes.
* Encapsulation reads zero rows if public-key admission fails. On admission, it reads all 256 rows in order. With arbitrary row eligibility, it sends a selection bit of one to `pick` exactly at the first eligible row if one exists. Successful return requires admission, an eligible row and success of the single encryption call. The converse is checked too.
* Both wrappers request one full tape erase. The [byte loop results](../byte-loops/) separately check the stores. The [reader proof](../../tape/CBMC.txt) and [typed reader](../tape-init/) address byte contents and initialization.
* The negative controls change a cursor advance, shorten the sampler to 255 draws and allow a later valid row to repeat the selection. Each altered source must fail the corresponding labeled assertion. Only the successful runs contribute to the property counts.

## Boundary of the check

[extract.py](extract.py) takes function bodies directly from the C sources. In the complete tape source it inserts the observation call before the single copy. Removing this insertion must give the original bytes. The exact-size, non-null call path is the scope here. Unsupported selectors, null arguments and wrong lengths have separate [wrapper checks](../../tape/README.md).

[monitor.c](monitor.c) abstracts work that cannot affect these control decisions under the stated helper contracts. Initialization supplies the profile count and real size lookup. Arithmetic, serialization, validation, action, hashing inside encryption, masking and clearing have abstract results or effects. The monitor observes every row comparison and selection bit in the message sampler. Ciphertext contents are outside its scope. No pointer into the private cursor is retained by a helper. Neither entropy independence nor cryptographic security follows from counting calls. CBMC checks the normal defined C unsigned semantics, including the deliberate mask wrap in `finish`. It enables bounds, pointer, signed overflow, shift, division and unwinding checks. Loop limits are 532 globally and 10 for the mask loop, with unwinding assertions enabled.

## Run

Use `sh replay.sh provider` from the package root. On a split multilib system set `I386_HEADERS` as described in the [CBMC guide](../bmc/README.md). To retain individual input files and complete solver logs, run `python3 -IBS run.py --work /path/to/fresh-directory` here. The shorter `python3 -IBS run.py --inventory` compares source digests, the list of expected jobs, property counts and control fingerprints without executing CBMC. Each generation report contains 236 properties and each sending report 278. The inventory checks these counts and the digest format. Only replay recomputes the property digests.
