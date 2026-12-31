# Classical Chord games with lazy H and bounded sampling

The proof chain starts with the [existing Chord definitions](../easycrypt/README.md). It models a single recipient and a classical adaptive observer. A lossless procedure terminates with probability one. A lossless distribution has total mass one. Three separate results concern the law of the inputs, the guessing experiment and the composition of those two stages. The receiver exposes one rejection outcome and failed private setup ends the experiment before the observer starts. Applications that disclose error codes, elapsed time, entropy contents or retry counts require a separate observation model.

The main result is `byte_two_stage` in [Entropy.ec](Entropy.ec). It bounds the contribution from adaptive pre-reveal decapsulation by $q_D/M$ inside the event bound, for independent random bytes under the stated decoding assumptions. The probability of a direct H query at the selected message remains in the bound. The proof record covers 178 local lemmas in 31 files. Three previously checked files are replayed as dependencies.

## Input law

[KeyPool.ec](KeyPool.ec) models the two iterations of [ch_keygen](../../c90/chord.c) after public argument checks. A row is a latent draw and can carry all auxiliary state needed to reproduce the callback and base action. The theorem `key_model` checks the loop for every pair of rows, including the number of callback calls. It checks the chosen row and whether any row survives, abstracting cleared output as `None`. If a valid first row was selected, a later arithmetic failure leaves the choice intact. A later callback failure still cancels it.

For two independent rows with the same law, let $R$ be the probability of a successful callback, $E$ the probability of a successful callback and completed nonidentity action, $I$ the corresponding identity case and $F$ the probability of callback success followed by arithmetic failure. No independence between those predicates on a single row is required.

| Keygen outcome | Probability |
| --- | --- |
| Random source failure | $1-R^2$ |
| Internal error | $FR+IF$ |
| Exhausted | $I^2$ |
| Success | $(R+I)E$ |

The successful selected row has the single-draw law conditioned on eligibility. In particular, if actions can fail depending on the tape, the conditioning includes their completion.

[MessagePool.ec](MessagePool.ec) models the first-valid scan of `draw_message` before digit decoding. The loop terminates, reads through the final row even after an early choice, and stops on the first callback failure. [MessageLaw.ec](MessageLaw.ec) checks the call count and the four control outcomes for arbitrary lists. [Callback.ec](Callback.ec) establishes the product distribution after conditioning a whole tape on successful callbacks. [Pool.ec](Pool.ec) proves the selected-row law for every nonnegative draw budget.

For an independent identically distributed sequence of $n$ message rows, put $S=\Pr[\text{callback succeeds}]>0$ and $V=\Pr[\text{candidate valid}\mid\text{callback succeeds}]$. The callback failure, exhaustion and success masses are $1-S^n$, $S^n(1-V)^n$ and $S^n(1-(1-V)^n)$. The scan itself has no internal arithmetic error in this model. Later encryption and decryption predicates remain separate. For $n=256$ the successful row has the single-draw law conditioned on both callback success and candidate validity.

[Joint.ec](Joint.ec) combines the two independent pools. The success mass and conditional law are

$$
P=(R+I)E S^{256}(1-(1-V)^{256}),\qquad
D = D_K\!\mid\mathrm{eligible}\;\times\;D_M\!\mid(\mathrm{callback}\land\mathrm{valid}).
$$

The theorem `conditional_inputs` assumes positive joint success. The conditioning statements refer to rows before decoding, and include all row-dependent gates represented by those predicates.

## Prefilled entropy

[Tape.ec](Tape.ec) proves that equal-width slicing is a left inverse of flattening on the support of an independent row draw. Applying the library theorem `dlist_dlist` then yields an equality of distributions. For width $w$ and count $n$, slicing $wn$ independent octets into $n$ consecutive blocks has exactly the law of $n$ fresh independent calls of width $w$. The general proof allows any independent identically distributed source and the concrete instance uses the uniform distribution on the 256 integers from 0 to 255 inclusive.

[Cursor.ec](Cursor.ec) gives an imperative model of [tape_read](../../c90/tape/tape.c). A rejected request leaves the cursor unchanged. For correct requests, `cursor_model` verifies that collecting the rows from an exact-length tape produces precisely the slices, terminates with zero remaining bytes and leaves an empty unread suffix. [TapeLaw.ec](TapeLaw.ec) extends the distribution equality to every deterministic downstream function of those rows and checks the length and completion gates. A supported profile, non-null inputs, exact positive lengths, a successful core result and zero leftover bytes are required. The profile widths below are checked against expressions extracted from [the size table](../../c90/field.c).

| Profile | Keygen | Encapsulation |
| --- | --- | --- |
| 128 | 2 × 38 = 76 bytes | 256 × 130 = 33,280 bytes |
| 192 | 2 × 52 = 104 bytes | 256 × 194 = 49,664 bytes |
| 256 | 2 × 66 = 132 bytes | 256 × 258 = 66,048 bytes |

The length formula rejects a 66,048-byte request if the largest `size_t` is 65,535. That mathematical guard result does not certify a 16-bit build. [TapedPools.ec](TapedPools.ec) shows the product of two independently prefilled tapes induces exactly the raw pool law after arbitrary fixed row decoders, and supplies the same conditional input law on successful selection.

The caller supplies the entropy. The proof assumes fresh independent inputs, a fixed requested width at each correct call and deterministic row decoding. A stream with dependence between requests, shared tape reuse, provider side effects or adaptive widths falls outside the equality. The cursor proof uses integer arithmetic and logical lists. It does not interpret C addresses, prove object validity, measure timing or check the physical erasure of buffers.

## Fair-bit experiment and adaptive access

[LazyKey.ec](LazyKey.ec) replaces an assumed distribution on complete H tables with an initially empty finite map. In the real branch the displayed fresh key is also the first entry at the privately selected message. The independent branch starts with an empty map. Both branches display an independent sample from `dk`. On a direct H call a fresh candidate is drawn and inserted only on a miss. Decapsulation routes accepted messages through the same map. It draws and discards a candidate on a rejected call. These draws are private, lossless and independent of the observer. The ideal interpretation uses a uniform 32-byte key law. The proof does not identify that law with any implementation of SHAKE.

The observer receives the public key after setup. It can ask for G and H values, request decapsulation if CCA is enabled and reveal the challenge on demand. Repeated reveals return the same pair. After reveal, the challenge ciphertext is excluded. The code checks the full re-encryption comparison and an H-independent receiver predicate. A failed private setup returns false without starting the observer.

The proof maintains agreement of the two lazy maps off the hidden message until a designated event $J$. This event is the union of a direct H query at that message and a successful pre-reveal response using the same message. The latter requires a pre-reveal request for the challenge ciphertext and is impossible in CPA mode. [Fair.ec](Fair.ec) instantiates EasyCrypt’s `LorR` fair coin experiment. With lossless sampling and observer procedures, the checked result is

$$
\left|\Pr[\mathrm{guess\ correct}]-\frac12\right|
   \le \frac12\Pr_{\rm independent}[J].
$$

[Condition.ec](Condition.ec) decomposes an arbitrary lossless joint world-message draw into its two conditional laws. The setup test can depend on both components. For positive success mass $p$, the unconditional fair guessing bias equals $p$ times the bias with the draw conditioned on passing setup. The designated event probability scales by the same factor. When $p=0$, the fair guessing probability is exactly one half. [Retry.ec](Retry.ec) also verifies a policy with an arbitrary positive number $r$ of private independent **whole setup** attempts, a single observer and first successful selection. Its success factor is $1-(1-p)^r$. This policy refreshes the entire world on each draw. Reusing the same recipient, disclosing intermediate results or resampling individual failures can give a different law. The C library does not automatically implement this retry policy.

## Composed result

[Combined.ec](Combined.ec) defines `Staged`. It draws the two pools and returns false if either fails. On success a decoder kernel $f$ takes the selected rows to a distribution on the world and message. This can include recipient construction, the G table and additional state. The remaining setup predicate, receiver behavior and observer calls are those of `Lazy`. The available G values, public key and ciphertext must come from the same world. The intended ideal random G and its independence still require an instantiation of $f$.

[Bound.ec](Bound.ec) verifies an exact branch probability equality and an inequality. For each fixed challenge bit, the probability of a true response in `Staged` is $P$ times the corresponding probability in the lazy experiment with input law $D$ followed by $f$. Consequently the fair guessing bias is bounded by

$$
\frac{P}{2}\Pr_{\rm independent,\; D\,\mathrm{then}\, f}[J].
$$

The result assumes lossless row laws, positive message callback and joint selection probabilities, a lossless H sampler and an observer that terminates under lossless oracle calls. The program inequalities use the branch response probabilities. Interpreting them as success probabilities for a fair coin also requires the decoder to be lossless. The decoder may represent later failures with a private setup gate. The event probability has no concrete bound here. Neither this result nor the optional retry policy assumes that conditioning an incomplete action on success recovers the distribution of a total action.

## Bounding the pre-reveal contribution

[Prefix.ec](Prefix.ec) and [Observe.ec](Observe.ec) restrict the observer to a conventional pre-challenge phase and a post-challenge phase with shared state. One public quota $q_D\geq 0$ limits the total decapsulation requests forwarded across both phases. Each forwarded request consumes a slot, including rejections. G and H remain available to both phases. A separate prefix procedure logs the accepted candidate of each successful request before the reveal. This log has at most $q_D$ entries, even if some candidates repeat. The post-challenge phase cannot change the early event.

[Delay.ec](Delay.ec) and [Early.ec](Early.ec) show how to bound the probability of this event in the independent-key branch. First, the private setup gate may be removed to upper-bound a pre-reveal disclosure. A failed gate does not start the observer. Then, **if the message is independent of the world before that gate**, sampling the message can be delayed until after the logged phase. The observer remains adaptive in this phase. For a message law with every point mass at most $a$, the chance of hitting the log is bounded by $q_D a$.

[Advantage.ec](Advantage.ec) combines those facts with the lazy-map coupling. For a uniform message from any nonempty list of $M$ distinct messages, the resulting fair guessing bias satisfies

$$
\left|\Pr[\mathrm{guess\ correct}]-\frac12\right|
 \leq \frac{\Pr_{\rm independent}[\mathrm{direct\ H\ query\ at\ the\ chosen\ message}] + q_D / M}{2}.
$$

This is a bound on the pre-reveal contribution for the specified two-phase observer. It assumes lossless samplers and both observer phases. It applies to the lazy game with the stated product input law, independently of whether that law can be obtained from a particular decoding kernel. The theorem does not condition the experiment on passing setup. Replacing the product draw with an arbitrary correlated law or conditioning on success would require additional reasoning. The direct H term is still open.

## From sampled rows to the two-phase result

[Factor.ec](Factor.ec) constructs a family of decoding kernels for which the independence needed by the pre-reveal argument follows from the pool law. A kernel `build` draws a world from the selected key row. A function `parse` maps the selected message row to a message. The proof `separate_law` identifies the resulting law as the product of those two marginals. Subsequent setup can still depend on both values. For any message $x$, `message_atom` gives the exact point mass when the conditioning event has positive probability.

$$
\Pr[X=x]=
\frac{\Pr[\mathrm{callback}\land\mathrm{valid}\land\mathrm{parse}(U)=x]}
     {\Pr[\mathrm{callback}\land\mathrm{valid}]}.
$$

Here $U$ is one raw message row. A concrete upper bound $a$ on this ratio must account for all rows that decode to the same message. The theorem `zero_pools` handles a lossless raw draw with zero probability of successful selection. Both branch response probabilities then vanish.

[Linked.ec](Linked.ec) replaces the declarative success test and choice in `Staged` with the procedural sampler in [PooledSource.ec](PooledSource.ec). For the separated kernel, `linked_two_stage` gives the bound

$$
\frac{|\Pr[\mathrm{response}=1\mid b=1]-\Pr[\mathrm{response}=1\mid b=0]|}{2}
\ \leq\ \frac{P}{2}
  \left(\Pr_{\rm independent}[\mathrm{direct\ H\ query\ at\ }X]+q_D a\right).
$$

The event on the right is measured in the independent lazy experiment with the two marginal laws above and its setup gate intact. The proof assumes a nonnegative quota and atom bound, positive callback and joint selection probabilities, lossless row and H distributions, and observer phases that terminate under lossless oracle calls. A lossless `build` is needed to interpret the left side as a fair guessing bias. Both the direct H term and the connection between a concrete world constructor and the intended ideal G remain open.

## Independent bytes and the message point bound

[Radix.ec](Radix.ec) derives an integer distribution from the octet source. If a row has $n+1$ bytes, let $h$ be the number of possible high-byte values after masking. For $n\geq 0$ and positive $h$ dividing 256, reducing the first byte modulo $h$ and using big-endian order gives the uniform distribution on the integers from 0 to $L-1$ where $L=h\cdot256^n$. The proof uses the quotient and remainder identities for mixed-radix encoding.

[DigitLaw.ec](DigitLaw.ec) assumes a positive message radix $B$ with $M=B^2\leq L$. The `reads_bytes` condition requires the callback to succeed on every supported message row, validity to mean the masked value is below $M$, and parsing on valid rows to encode its quotient and remainder modulo $B$. The encoder must be injective on the digit pairs for the point bound. The proofs derive the message probabilities from those assumptions.

* The probability of a valid row is $M/L$. The exact probability of exhausting the 256 message draws is $(1-M/L)^{256}$. If $L\leq 2M$, `tight_budget` bounds this probability by $2^{-256}$. This bound concerns message retries alone.
* Conditioned on row validity, the digits have the product of two uniform laws on $[0,B)$. Every encoded message has mass at most $1/M$.
* [Entropy.ec](Entropy.ec) proves `readback_result` for every predicate on returned rows under positive callback and selection probabilities. Its right side uses two independent prefilled byte buffers. The theorem `byte_two_stage` instantiates the preceding bound with $a=1/M$ and with $P$ defined by the prefilled buffers. It also covers zero selection probability. The hypotheses on the H sampler, observer, quota and world construction remain in force.

For the three profiles the intended parameter pairs $(n,h)$ are $(129,32)$, $(193,128)$ and $(257,2)$. The corresponding $L$ values are $2^{1037}$, $2^{1551}$ and $2^{2057}$. [The existing Lean parameter checks](../distributions/Parameters.lean) and [byte-mask proof](../distributions/RawBytes.lean) treat the mask and profile arithmetic separately. Matching their inputs to EasyCrypt and verifying that the C helpers implement `reads_bytes` remain separate obligations. An unavailable or correlated entropy source falls outside this specialization. The earlier conditional laws still handle modeled callback failure.

## C90 control expressions

[extract.py](extract.py) preprocesses [chord.c](../../c90/chord.c), [field.c](../../c90/field.c), [checked.c](../../c90/checked/checked.c) and [tape.c](../../c90/tape/tape.c) together. With minimal stand-in standard headers, it checks the unsigned-short and unsigned-int limb selections under 32-bit and 64-bit `unsigned long` configurations. The generator parses each configuration with pycparser 3.00. The recorded extraction used GCC 14.2.0. It records SHA-256 digests of the canonicalized syntax of 11 functions and requires identical generated terms and digests for both configurations.

The translator traverses selected C expressions for the profile widths, loop counts, flag updates, selection and retention controls, status codes, length guards and tape cursor arithmetic. [Source.ec](Source.ec) holds those terms. The control structure surrounding them and the meaning of helper calls are reviewed manually. In particular, callback and arithmetic outcomes, the nonidentity and candidate tests, and the difference accumulator are inputs to the extracted terms. The label of a selected row stands for the output derived from that row. Boolean flags must be 0 or 1 for the translations of bitwise operations and `1U-flag`. Casts must preserve those values. Integer expressions require in-range arithmetic, nonnegative sizes and valid buffer offsets.

| Checked statement | Scope |
| --- | --- |
| [Bridge.ec](Bridge.ec) | The two key rows produce the modeled status, both selected row labels and call count. The 256-step scan with extracted predicates terminates and agrees on return code, row and call count. The sender's final status and output controls agree for both encryption outcomes. |
| [PooledSource.ec](PooledSource.ec) | `Sampled` runs the key controls and, on success, the imperative message scan. It sets the later encryption flag to true to isolate selection. The resulting success mass is $P$. For every predicate $T$, the probability of success and $T$ on the returned pair is $P D(T)$ when $P>0$. |
| [Decision.ec](Decision.ec) | After public argument checks and parsing, receiver status and retention agree with the checked success flag. The link to the game assumes that the receiver gate matches the modeled checks, recovery yields the stated candidate and a zero difference is equivalent to equal re-encryption. |
| [Readback.ec](Readback.ec) | Extracted profile widths, length checks, cursor steps and wrapper acceptance agree with the logical tape model. The step uses an offset into a valid byte sequence. |

None of these syntax checks certifies the translator or the compiled C program. In particular the game proof does not discharge C memory safety, object lifetimes, aliasing, arithmetic helper semantics, secret erasure, timing, or the equality of the modeled latent row distribution and a given entropy provider.

## Replay and scope

Use the [EasyCrypt and Why3 setup](../easycrypt/README.md#replay) with EasyCrypt r2026.10 and Z3 4.12.6. From this directory run

```sh
sh check.sh > /tmp/chord-game-lift.txt
cmp CHECKS.txt /tmp/chord-game-lift.txt
```

Run `python3 -IB audit.py` on a host with pycparser 3.00 and a C preprocessor available as `cc` or `$CC`. The audit checks the stored hashes and declaration inventory without invoking a prover. It calls `python3 -IB extract.py` to compare the stored terms to a fresh extraction. Seven in-memory C edits must change the generated expressions. An eighth changes only the length copied by `memcpy` and must change the enclosing function digest even though the generated control terms are unchanged. After reviewing any C or translation changes, `python3 -IB extract.py --write` replaces `Source.ec`. Inspect the diff, repeat the proof replay and update the record only on success.

The script `check.sh` replays each local proof file as a direct target in a temporary directory, including the three earlier files imported from [easycrypt](../easycrypt). It lists the source hashes and reports declaration names only after successful compilation of each file. Two separate negative controls reverse the lazy cache insertion condition and replace OR with AND in the key completion test. Each must fail during proof replay. [CHECKS.txt](CHECKS.txt) reports the new declarations and marks the earlier files as dependencies.

The trust boundary includes the imported EasyCrypt libraries, their logical foundations, Why3, Z3 and the mapping of program predicates to the actual implementations. Separate C obligations include byte layouts, callback contracts, argument validity, bounded arithmetic and the configuration of an actual linked binary. No statement here establishes quantum oracle access, a computational hardness premise, a complete FO transformation or a numerical bit-security level.
