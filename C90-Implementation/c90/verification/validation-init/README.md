# Public validation and recursive collection

[Source](../../action.c) · [Proof view](annot.py) · [Callee contracts](helpers.acsl) · [Replay](replay.py)

This supplement checks initialization, array bounds, the recursive split and the write frame of `ch_valid` and `collect`. It keeps all three collector calls, including both recursive calls, with the original arguments. Two extra helpers belong to the proof view.

## Checked properties

* The guard reads the context length before using the candidate. A length of zero or greater than `CH_MAX_N` takes the short-circuit path and returns zero. Only the length must be initialized in an otherwise valid context for that path.
* Whenever execution reaches the first loop, it initializes the active prefix of `seen`. Each subsequent scan starts a fresh count at zero. After processing `i` entries the count is at most `i`, the compacted prefix of `indices` is initialized and every recorded index is within the active range. No initialized tail is required of either local array.
* Each collector call receives a nonempty, initialized span of in-range indices. The point, curve, product, active flags and selected primes satisfy the initialization contracts at both recursive calls. Each child has strictly smaller positive count. The right child receives the offset suffix and the left child receives the matching prefix. Both product loops have variants. The collector can write only the active flag range and the product. On return both remain initialized and the status is in `{-1, 0, 1}`.
* On normal return the validator leaves caller storage unchanged and returns a bit. The outer scan has no termination claim here. The separate [progress analysis](../deductive/progress.py) uses stronger arithmetic assumptions.

## Results by configuration

The [LP64](results/lp64.txt) run uses 33 limbs of type `unsigned int` with 32-bit words. [Forced short on LP64](results/short.txt), [ILP32](results/ilp32.txt) and [16-bit int](results/int16.txt) each use 65 limbs of type `unsigned short` with 16-bit words. The production macros are selected in [internal.h](../../internal.h). All four configurations give the same counts.

| Function in the proof view | Discharged goals | Runtime goals | Initialization goals | Initialization sites |
| --- | ---: | ---: | ---: | ---: |
| `collect` | 343 | 42 | 31 | 23 |
| `ch_valid` | 452 | 36 | 29 | 19 |
| `copy_num` | 39 | 8 | 4 | 4 |
| `view_inputs` | 4 | 0 | 0 | 0 |
| **Per configuration** | **838** | **86** | **64** | **46** |

The four fresh runs together discharge 3,352 goal instances, including 344 runtime obligations and 256 initialization obligations. Each uses the same 46 initialization sites. The repeated checks across machine configurations and the subgoals from splitting are counted as instances.

## Replay and evidence

Use Python 3.11 or later with Frama-C 25.0-beta (Manganese), Why3 1.5.1, Qed, CVC4 1.8 and Z3 4.13.3. Set `FRAMAC_WP` to a matching launcher when needed. Run from this directory.

```sh
python3 -IBS annot.py
python3 -IBS replay.py --inventory
python3 -IBS replay.py
```

The first command prints the annotated C. The inventory command checks the stored digests, model choices, guard lists, goal counts and totals for consistency without invoking a prover. The final command runs fresh proofs and compares their property counts and guards with the records. Use `--model lp64` to replay just that model. Use `--work` to keep generated C, normalized output, solver logs and JSON in a fresh directory, or `--record` with a separate new directory for new summaries.

Each positive run uses the WP typed memory model, `-wp-rte`, `-rte-initialized` on the selected function, `-wp-split`, `-wp-check-memory-model`, no cache and one worker. Each external solver has a six-second timeout per goal, reduced to two seconds on the negative controls. The replay checks the normalized limb type, limb count expression and prime array extent. The records list every function’s WP property counts and printed initialization assertions. Each configuration must include all 21 collector preconditions at the call from `ch_valid` and both sets of 21 at the recursive calls. A single assertion can yield several subgoals. Runtime counts include initialization obligations, and the total includes all runtime obligations.

Two disposable LP64 mutations delete the flag initialization or drop the index store while keeping its count increment. Each corresponding prefix-preservation obligation must remain unproved. These sensitivity checks fall outside the success totals. An unproved goal alone cannot establish a counterexample.

## Assumptions and correspondence

1. The caller must supply live typed objects, initialized scalar arguments, valid storage and the stated disjointness. For an in-range length, the validator needs an initialized candidate separate from the context, an initialized active prime prefix and the fields specified by `prepared`. Those include the length, active word count, multiplication factor and all limbs of the modulus, one, two, half and order. The active word count must lie between one and `CH_LIMBS`. The collector requires pairwise separation of the context, point, curve, active index and flag spans and the product. Its two writable areas have different allocation bases from each other and from the read-only inputs. WP checks these conditions on entry from the validator and at recursive calls.
2. The external arithmetic and coordinate routines in [helpers.acsl](helpers.acsl) have explicit initialization, validity and write-frame contracts. They may compute arbitrary values within those contracts. Successful `multiple` calls must initialize the returned coordinates. The frame facts on `ch_set`, `ch_scale`, `ch_add` and `multiple` explicitly preserve initialized disjoint contexts, curves or numbers. These are assumptions about the callees, justified by their write footprints under ordinary live storage. The [field](../deductive/defined.py) and [coordinate](../deductive/coords.py) supplements address related contracts separately. This package assumes the helper semantics and context preparation at its boundary. Composing the separate proof units still requires a contract correspondence argument.
3. The generator takes the type prefix and the two complete definitions from `action.c`. It checks the helper declarations against the original signatures. Removing the inserted annotations and reversing the exact substitutions must reproduce the selected source. Two scalar assignments use a neutral `+ 0` so WP 25 tracks the initialization of a named return value. Three aggregate assignments become calls to `copy_num`. Its checked loop initializes every limb and copies the original value at that position on disjoint storage. Three read-only proof parameters identify the context, the curve and the accumulated product so the loop can also establish preservation of their initialization. The proof inserts one call to `view_inputs` after collection. Its body discards both parameters. It has a checked empty write frame and converts four checked limb initialization conditions into the predicates used by the following code. The generator verifies the side-effect-free body and reverses the insertion. This correspondence uses ordinary C value assignment and makes no statement about padding or object representation.
4. The proof trusts the typed projection, C frontend, verification-condition generator and provers. The result is partial correctness in the specified models. Stack capacity, compiled execution, timing, mathematical validity of a curve and cryptographic security remain outside its scope.
