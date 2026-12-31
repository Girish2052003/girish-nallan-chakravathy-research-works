# Girish Nallan Chakravathy — Research Works

## Round 18 · SG-DIFRA Chord KEM v1 in C90

[C90 source and results](C90-Implementation/README.md) · [C90 proof coverage](C90-Implementation/VERIFICATION.md) · [Five-phase verification record](C90-Implementation/CLAIMS.md) · [Review manuscript](C90-Implementation/review/Chord-v1-review.pdf) · [Verification supplement (PDF)](C90-Implementation/review/Chord-v1-supplement.pdf) · [Machine-checked Lean proofs](C90-Implementation/assurance/standalone/README.md) · [Projective proofs](C90-Implementation/assurance/formal/README.md) · [Security assumptions](C90-Implementation/ASSUMPTIONS.md) · [Conditional bounds](research-isogenies/round18/CHORD_PROOFS.md) · [Recovery record](C90-Implementation/RECOVERY.md) · [Literature screening record](C90-Implementation/PRIOR_ART.md#separate-screening-record)

The [portable C90 implementation](C90-Implementation/c90/README.md) includes key generation, encapsulation, explicit rejection, SHAKE256 and an optional [fixed-capacity interface](C90-Implementation/c90/checked/README.md). For each full-size profile the reconstructed code matched the published public key, secret key, ciphertext and shared key byte for byte. The [complete single-file checked C90 build](C90-Implementation/c90/single/chord_checked.c) and the multi-file library also passed [exchanges using the last allowed draws](C90-Implementation/c90/checked/FULL.txt). Only two of eight historical core files match their earlier digests. The [execution records](C90-Implementation/evidence/README.md) include GCC and Clang, both limb widths, i386 emulation, ASan/UBSan and full-profile Memcheck runs.

Lean checks T1–T8, [all three prime certificates](C90-Implementation/assurance/fields/README.md), [limb arithmetic](C90-Implementation/c90/verification/limbs/README.md), [message restoration](C90-Implementation/c90/verification/zmod/README.md), [public validation from Montgomery arrays to group orders](C90-Implementation/c90/verification/abscissa/README.md) and [sampling laws](C90-Implementation/assurance/distributions/README.md) under the stated hypotheses. [EasyCrypt](C90-Implementation/assurance/easycrypt/README.md) checks classical single-recipient games with adaptive queries before and after the challenge. [CBMC API checks](C90-Implementation/c90/verification/dispatch/README.md), [read bounds](C90-Implementation/c90/verification/reads/README.md), [write bounds](C90-Implementation/c90/verification/ranges/README.md), [stack bounds](C90-Implementation/c90/verification/stack-use/README.md) and [optimized trace certificates](C90-Implementation/c90/verification/trace/README.md) have separate call, memory and compiler assumptions. The [replay guide](C90-Implementation/REPLAY.md) and [evidence inventory](C90-Implementation/evidence/inventory.txt) describe the checks.

The [single-use entropy interface](C90-Implementation/c90/tape/README.md) adds a third [single-file C90 build](C90-Implementation/c90/single/chord_tape.c) with the same wire format. [Frama-C WP](C90-Implementation/c90/verification/deductive/README.md) checks modular contracts for all 81 library functions, including the two optional interfaces. The [proof ledger](C90-Implementation/VERIFICATION.md#accounting-for-the-c-proof-records) breaks down 47,231 WP obligations and 102,076 CBMC property instances by scope. The [private action model](C90-Implementation/c90/verification/action-links/README.md) accounts for all 56 rounds. The [classical game proofs](C90-Implementation/assurance/game-lift/README.md) now start from independent tape bytes and retain a direct hash-query probability in the bound. [Source](C90-Implementation/c90/verification/source-flow/README.md) and [object](C90-Implementation/c90/verification/tape-trace/README.md) trace arguments cover specific observations under documented assumptions.

**Research only.** Concrete action correspondence, bounded completion, end-to-end C refinement, whole-program memory safety and constant-time execution remain open. The security arguments depend on a computational prediction assumption, ideal oracles, external reduction results and implementation transfer conditions. No bit strength, unconditional post-quantum security, independent review or deployment approval is claimed.

## Round 18 · A compact KEM from four isogeny differences

This separate research candidate uses two pairs of sign classes in a CSIDH-style group action. The sender and receiver compute the same polynomial value even when their chosen signs differ. All three profiles ran end to end. At the 192 target, the public key occupies 194 bytes, the private key 104 bytes and the ciphertext 388 bytes.

**Research only.** The IND-CPA and IND-CCA results require an unverified cycle prediction assumption and ideal hashes. The 128, 192 and 256 labels are design targets. No concrete security level or global originality has been established.

[Run the KEM](research-isogenies/round18/README.md) · [Problem and proofs](research-isogenies/round18/PROBLEM.md) · [Security conditions](research-isogenies/round18/SECURITY.md) · [Full-size verification](research-isogenies/round18/VERIFICATION.md) · [Prior work](research-isogenies/round18/RELATED.md)

## Round 17 · Standalone ternary KEM with fixed-width ciphertexts

The systematic construction uses SG-DIFRA's private decoder and compresses away every public masking row. Its single-recipient IND-CPA and IND-CCA security is conditional on a generated ternary decoding problem and ideal hashes. At the 192 research target the primary layout has a 7,088,151,760-byte public key, a 96-byte private key and a 1,871,132-byte ciphertext. We proved an honest decoding-failure bound and evaluated three published classical decoding cost models. The concrete $2^{191}$ KEM security claim remains open.

[Construction, three profiles and runnable exchange](research-2028/round17/README.md) · [Systematic-key proof](research-2028/round17/SYSTEMATIC.md) · [Finite-cost evidence](research-2028/round17/EVIDENCE.md)

## Round 16 · A single hardness assumption for standalone SG-DIFRA

The receiver's private decoder and the sender's public masking step can now be analyzed using the same generated ternary decoding problem. The new layout has conditional IND-CPA and IND-CCA reductions in the quantum random-oracle model. The 192 target has a 12.62 GB public key and a 4.80 MB ciphertext. These are calculated byte costs. Establishing a concrete work factor and achieving practical public-key sizes remain open.

[Construction, sizes and runnable example](research-2028/round16/README.md) · [One-distribution reduction and loss](research-2028/round16/MATCHED_PROOF.md) · [Unique-witness theorem](research-2028/round16/UNIQUE.md)

## Round 15 · Standalone SG-DIFRA and its security assumptions

The primary research construction runs its own key generation, encapsulation and private decoding. Its IND-CPA and IND-CCA reductions rely on two average-case ternary decoding problems and the stated hash model. It requires no Classic McEliece or ML-KEM key. The concrete hardness of those distributions is open, including the proposed 192 target.

Round 15 also records optional hybrid experiments. On 29 September 2026 the German BSI advised against Classic McEliece for new designs following advances in structural cryptanalysis. The McEliece hybrid is a historical comparison; its 351-byte middle ciphertext is a hybrid measurement. [Classic McEliece assessment and sources](research-2028/round15/CLASSIC.md)

[Standalone proof](research-2028/round15/NATIVE_PROOF.md) · [Runnable native example](research-2028/round15/README.md) · [Sizes and limits](research-2028/round15/SIZES.md)

## Round 14 · A code-based differential KEM with conditional IND-CCA security

Round 14 implements a private sparse-check decoder and proves exact recovery for every permitted error pattern. Under two average-case ternary decoding assumptions it gives IND-CPA and, in the quantum random-oracle model, IND-CCA security for one recipient with classical decapsulation queries. A quantum distinguisher with nonnegligible advantage yields a solver for one of two generated fixed-challenge SG-DIFRA collision distributions. The construction draws its security from coding theory. Its three illustrative layouts have exact byte counts and unverified security strengths.

[Construction and runnable example](research-2028/round14/README.md) · [Secrecy proof](research-2028/round14/CCA_PROOF.md) · [Search reduction](research-2028/round14/WITNESS_PROOF.md) · [Parameter costs](research-2028/round14/PARAMETERS.md)

## Round 13 · Worst-case inversion within a generated family

For exactly uniform affine disguises of a permutation power map, success on random keys and ciphertexts transfers to every promised instance in the same family. The new cubic candidates have exact private decoding and admit public polynomial-time inversion. A separate native KEM based on two commuting finite differences gives perfect agreement, but its shared value is predictable even with succinct public evaluators in the quantum model. Round 13 implements both families, measures encoded sizes and distinguishes generic quantum query thresholds from security ratings.

[Results and runnable experiments](research-2028/round13/README.md) · [Worst-case reduction](research-2028/round13/ORBIT_REDUCTION.md) · [Three target profiles](research-2028/round13/PROFILE_BOUNDS.md)

## Round 12 KEM reductions, 18 November 2026

Breaking the hashed-permutation KEM in the stated ideal-hash models yields a collision witness for a cubic SG-DIFRA potential on a fresh key and ciphertext. The converse also holds. Two implemented private-key candidates have perfect decoding, but each admits public polynomial-time inversion. A third result rules out any correct KEM that retains the exact Round 11 planted graph and color-table keys as the vertex count grows. A secure native key generator and concrete work factors remain open.

[Results, encodings and tests](research-2028/round12/README.md) · [Reduction to generated differential search](research-2028/round12/GENERATED_DIFFERENTIAL_REDUCTION.md) · [Planted-key theorem](research-2028/round12/PLANTED_KEY_THEOREM.md)

## Round 11 KEM feasibility, 18 November 2026

Round 11 implements KeyGen, Encaps and Decaps, and tests two attempts to give the receiver a private advantage. For the exact Round 10 compiler, a specified public differential target admits a public search using at most three affine solves. A separately planted strategy answers every challenge, but its named color is unpredictable to the sender. The runnable permutation control has perfect correctness and a public inverse at all three profile sizes. **A secure original SG-DIFRA KEM remains open.**

[Implementation and results](research-2028/round11/README.md) · [Conditional IND-CCA reductions](research-2028/round11/TRANSFORM.md) · [Feasibility theorems](research-2028/round11/FEASIBILITY.md) · [Exact bytes and the three target profiles](research-2028/round11/SIZES.md)

## Local differential collision strategies over the ternary field

**Round 10, 18 November 2026.** Two response coordinates must reuse the same answer whenever they see the same local address. The quadratic decision problem is PSPACE-complete. Allowing a single square-free cubic monomial anywhere in the vector potential gives NEXP-completeness, even when every challenge can be answered on its own. Both reductions use at most five monomials per component.

A separate quadratic theorem shows when a short list of challenges can expose a contradiction. If every coordinate uses one of the two local views, a polynomial-size list suffices. With additional full-information helpers, the minimum list on a compact path can be exactly $2^n-1$ for $n$-bit addresses.

[Mathematical research note](research-2028/round10/README.md) · [Typeset paper](research-2028/round10/local_differential_collisions.pdf) · [Comparison with prior work](research-2028/round10/RELATED_WORK.md) · [Finite checks](research-2028/round10/VERIFICATION.md)

## 18 November 2026: challenge-coupled differential solvability

**Round 9 adds a new mathematical decision problem and complete written
reductions over F3.** One succinct polynomial map is fixed in public. For
each challenge, we ask whether some input and its specified translation
have the same output. The responding input may depend on the challenge.

| Potential degree | One specified challenge | Coverage of every challenge |
| --- | --- | --- |
| At most 1 | In P | In P |
| At most 2 | In P | coNP-complete |
| At most 3 | NP-complete | Pi2P-complete |

The higher classification concerns **universal worst-case verification**.
A strict separation from NP requires a complexity-class noncollapse
assumption. This is not a stronger encryption construction or a proof of
average-case or quantum hardness. Global novelty and a secure NCSG-only
KEM remain unestablished.

- [Definitions, complete proofs, reductions and numerical examples](research-2028/round9/CHALLENGE_COUPLED_DIFFERENTIAL_SOLVABILITY.md)
- [Assumptions and precise security boundary](research-2028/round9/ASSUMPTIONS_AND_SECURITY_BOUNDARY.md)
- [Primary-source comparison and novelty scope](research-2028/round9/RELATED_WORK_AND_CLAIM_BOUNDARIES.md)
- [Executable reductions and public decision algorithms](research-2028/round9/differential_challenges.py)
- [Verification report and reproducible evidence](research-2028/round9/VERIFICATION_REPORT.md)

The quadratic analysis also identifies easy cases and gives a public
algorithm with time O(3^min(k,m) poly(L)), where k is the number of challenge
coordinates, m the number of outputs, and L the input length. All historical
attack results remain applicable within their stated models.

## Current mathematical-family classification

**SG-DIFRA currently belongs to the NCSG finite-field discrete-differential constraint research family**: algebraic constraint-satisfaction problems over finite fields, organized through discrete derivatives and globally coupled nonlinear constraints. **NCSG means Nonlinear Constraint-System Geometry.** This is a precise **descriptive research classification**, not a claim of a new recognized mathematical discipline, universal novelty, a proven hardness assumption, or a completed secure KEM.

See the [canonical mathematical family, theorem-by-theorem proof status, simple example, and security boundary](MATHEMATICAL_FAMILY_AND_PROOF_STATUS.md). The older hidden-MDS/GRS and noisy-linear iterations are archived historical cryptanalysis only. The current program has **no complete NCSG-only KEM with established IND-CCA/QROM security**.

## 11 October 2026 follow-up

**No secure replacement KEM has been established.** The latest work adds stronger public-inversion proofs and fixes research-code and publication defects. It does not convert passed tests into a security certificate.

- [Follow-up results and exact scope](research-2028/ROUND8_FOLLOWUP_RESULTS.md).
- [Updated complete manuscript](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), [PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf), and [Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx).
- [Oracle-only local inversion and uniform fiber sampling](research-2028/attacks/public_oracle_local_inversion.py), with [regressions](research-2028/attacks/test_public_oracle_local_inversion.py).
- [Global constant-shift recovery](research-2028/attacks/public_global_shift_witness_recovery.py), with [high-width and inconclusive controls](research-2028/attacks/test_public_global_shift_witness_recovery.py).
- [Reproducible verification record](research-2028/evidence/round8-followup/README.md).

The new local theorem works through public evaluation when the source nonlinear table is polynomial in size. A 24-input-coordinate example with more than 282 billion possible inputs was inverted using 11,678 evaluations including verification. A further theorem shows that one precisely specified local ciphertext wrapper loses key secrecy whenever its correctness error is small. The global result exhibits easy high-primal-width instances, with its restricted distribution stated explicitly. These results eliminate candidate repair paths; they do not supply the missing original private trapdoor.

## Official repository and current documents

**The only official development branch is `main`.** All authoritative research, code, proofs, audit ledgers, source manuscripts, and generated PDF/Word binaries live on `main`. The previous Round-8 working branches were integrated through [PR #7](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/pull/7) and [PR #8](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/pull/8) and removed. The follow-up creates no additional published branch.

**Current authoritative paper:** [NCSG-only research source](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md) · [built PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf) · [editable Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx). These are research drafts; **none is a certified secure KEM or conference-ready submission**. The document titled [SG_DIFRA_REVISED](manuscript/SG_DIFRA_REVISED.md) and its [PDF](manuscript/SG_DIFRA_REVISED.pdf) / [Word](manuscript/SG_DIFRA_REVISED.docx) are preserved as shorter historical/cryptanalytic revisions, **not the official active algorithm**.

**Round-9 publication:** the [18 November mathematical supplement](research-2028/round9/CHALLENGE_COUPLED_DIFFERENTIAL_SOLVABILITY.md)
contains the new degree classification. It is published separately; the
October PDF/Word manuscripts above do not contain that new proof text.

**Round-8 evidence:** [proved, scoped attack and security gate](research-2028/ROUND8_PUBLIC_GLOBAL_CSP_SECURITY_LEDGER.md) · [public-only global witness attack code](research-2028/attacks/public_global_treewidth_witness_recovery.py) · [cumulative research status](research-2028/NCSG_ONLY_RESEARCH_STATUS.md) · [cumulative proof/design ledger](research-2028/SECURITY_REDESIGN_AND_PROOF_LEDGER.md) · [CI regression and PDF publishing workflow](.github/workflows/build-research.yml).

**Evidence boundary:** Round-7 public local inversion and Round-8 public bounded-width global recovery are proved under their precise mathematical models. The broader new NCSG-only KEM, three claimed security strengths, and classical/quantum IND-CCA claims **are not established**. A successful PDF build only validates artifact generation and specified regressions, not cryptographic unbreakability.

## Round 8 — public overlapping-constraint attack (10 October 2026)

**Security verdict:** The original local MaxEnt NCSG trapdoor remains rejected by Round 7's public right-inversion theorem. Round 8 additionally gives a precise public **global** witness-recovery attack for explicit ternary NCSG constraint systems with low induced width; even overlapping public factors can be solved efficiently without the planted witness. This is a scoped negative result, **not** a direct break of every possible global scheme or a positive KEM security certificate. The old SGD-R1/R2/R3 geometry is tested, but those historical parameter sets have **no certified security levels** and are not a complete redesigned KEM.

- [Round-8 global attack, exact proof, security/novelty ledger](research-2028/ROUND8_PUBLIC_GLOBAL_CSP_SECURITY_LEDGER.md)
- [Reproducible public-only global witness adversary, R1/R2/R3 fixtures](research-2028/attacks/public_global_treewidth_witness_recovery.py)
- [Content-updated active research manuscript (source)](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), [PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf), [Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx) (binaries built/pushed by successful GitHub Actions).

**Formal-closure boundary:** The Round-8 attack theorem is proved under its stated model, and corresponding code receives finite tests. **KEM IND-CPA, IND-CCA, QROM and exponential security are not formally verified**; no active NCSG-only KeyGen/Encaps/Decaps security specification exists, and no amount of unit testing establishes an unbreakable cryptosystem. The EUROCRYPT 2027 submission deadline has already passed as of this update; the credited research draft is not an anonymous conference submission.

## SG-DIFRA: attack-driven post-quantum KEM research

This repository hosts the **SG-DIFRA cryptanalysis and revision project**, based on the author-supplied 26-page `SG_DIFRA_PQC_KEM.pdf` manuscript with original PDF timestamp 11 September 2026.

**Security status: experimental, not independently validated.** The original manuscript proves several algebraic facts and correctness estimates. Its end-to-end IND-CPA/IND-CCA security relies on unproved distributional assumptions (MDS-HBCE and 1024-ary LPN), and its three profile estimates are not full attack-cost analyses. No finite collection of scripts establishes the absence of all cryptanalytic attacks.

The 2026-10-10 audit adds:
- an exact **cryptographic projection theorem**: the public NCSG geometry and master secret can be deleted without changing the distributions of the encryption-relevant public labels or the decryption result; this demonstrates that the NCSG component is not presently a security foundation;
- a **fixed-field scaling obstruction**: with `GF(2^10)`, the described distinct-evaluation-point GRS construction requires `M <= 1024`, so fixed finite profiles do not support an asymptotic negligible-advantage theorem;
- revised mathematical claims, separation of symbolic proofs from assumptions, executable toy attack regressions, and corrected publication-readiness terminology.

Files added in subsequent commits will be indexed here. Archive and verification materials are research artifacts, **not claims that the scheme is secure or certified**.

### Research and publication caution

The original paper lists author names. An actual double-blind conference submission, if accepted by the venue, requires an anonymized version and a check of the final call for papers. Public research repository material can affect anonymity; obtain venue-specific guidance.

**EUROCRYPT 2027:** The publicly listed submission deadline was September 17, 2026 (Anywhere on Earth); on October 10, 2026 that deadline has passed. Recheck the official conference site before planning any submission.

### Reproducibility

See `formal-verification-and-mathematical-proofs/` for claims and scripts, `manuscript/` for revised text, and `.github/workflows/` for artifact builds where available.

### File map (direct repository links)

- [Revised research manuscript source](manuscript/SG_DIFRA_REVISED.md)
- [Revised PDF](manuscript/SG_DIFRA_REVISED.pdf) and [editable Word](manuscript/SG_DIFRA_REVISED.docx) — built by [GitHub Actions](.github/workflows/build-research.yml); verify the latest successful run before treating a binary as present.
- [Original 26-page manuscript, text extraction](archive/SG_DIFRA_PQC_KEM_ORIGINAL_EXTRACTED_TEXT.txt) — for archival traceability only; mathematical typesetting may be degraded. The original uploaded PDF is authoritative.
- [Mathematical proof-status and cryptanalysis ledger](formal-verification-and-mathematical-proofs/INDEPENDENT_SECURITY_AUDIT.md)
- [Field, MDS and toy attack regression](formal-verification-and-mathematical-proofs/test_sg_difra.py)
- [Three profile correctness and specific attack arithmetic](formal-verification-and-mathematical-proofs/profile_bounds.py)

**Active direction:** NCSG-only; no ML-KEM, parallel KEM fallback, or pre-existing KEM as an ingredient. The archived MDS and noisy-linear constructs are prior iterations and must not be claimed as an original secure design.

**Scientific gate:** This is a reproducible *research draft*, not a submission-ready, formally proved or independently accredited KEM. Missing hard-distribution proofs cannot be asserted into existence.

## EUROCRYPT 2028 research target — October 2026 revision

**Research status (not a security certificate):** The *standalone* SG-DIFRA-MDS proposal has **not** been shown IND-CPA or QROM IND-CCA secure. Two central hardness assumptions (MDS-HBCE and q-ary LPN) remain unproved and without a complete classical/quantum concrete attack-cost analysis. The public NCSG fiber geometry is cryptographically redundant in the specified current label distribution; its valid NP-completeness theorems are kept and distinguished from cryptographic security.

The NCSG-only research track preserves the original theorems and attack-driven history while adding:
- [EUROCRYPT 2028 complete research-target draft](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md) — [PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf) / [Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx). Both binaries are generated and equation-gated in CI. This is **not** a submitted or accepted conference paper.
- [Security redesign and theorem ledger](research-2028/SECURITY_REDESIGN_AND_PROOF_LEDGER.md).
- [Exact key/ciphertext cost script](research-2028/profile_cost_audit.py); current SGD-R1/R2/R3 single ciphertexts need at least **77,414,400 / 487,710,720 / 2,786,918,400 bytes**, before framing.
- [Toy hidden-MDS subspace attack](research-2028/toy_hidden_mds_attack.py). Recovers planted positions in exhaustive small exact GF(1024) examples, **not** a real-size break.
- Automated mathematical integrity check of both Word/PDF manuscripts after build.

**Important research distinction:** algebraic identities, finite exhaustions, regression-test passes, and the statement of a conditional reduction **cannot prove** that all practical or future cryptanalytic attacks are impossible.

### Research milestones and independent validation gates

Unresolved cryptographic obligations are tracked openly as [new hardness-assumption analysis](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/1), [complete byte-level KEM and QROM audit](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/2), [ciphertext expansion redesign](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/3), [byte-exact original PDF archival](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/4), and [2028 CFP / anonymization readiness](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/5). [Original binary provenance](archive/SOURCE_ORIGINAL_BINARY_MANIFEST.md) records its exact SHA-256 and verifies that the extracted-text copy is not mislabeled as the original PDF.

### Author-directed NCSG-only reset (2026-10-10)

**Superseding instruction:** No external KEM, ML-KEM ingredient, hybrid security fallback, or borrowed code/noisy-linear construction forms the active SG-DIFRA research direction. Earlier GRS/noisy-linear work and its attacks are maintained only as historical, independently falsifiable research. The 2028 manuscript is [the active NCSG-only research draft](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), with [PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf) and [Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx) generated only after scientific checks. Its unconditional results include a multi-direction ternary discrete-curl integrability theorem, a constructive recovery proof, and a public bounded-degree ideal-membership attack. Code: [integrability regression](research-2028/math/multidirection_cocycle.py) and [rank distinguisher](research-2028/attacks/public_ideal_membership_break.py). See [current security and originality status](research-2028/NCSG_ONLY_RESEARCH_STATUS.md).

**STOP gate:** There is **no** standalone NCSG-based IND-CPA/IND-CCA proved KEM here, and no justified current or replacement 128/192/256-bit security claims. The no-holes request is not mathematically certifiable. Never label the active draft 'formally verified secure' or 'conference-ready' without completing the assumptions, reduction, full reference code, independent attacks, and venue formatting. EUROCRYPT 2027's listed submission deadline was 17 September 2026; EUROCRYPT 2028 is the next research target.

The binding NCSG-only, no-reuse-of-existing-KEM design constraint and all remaining cryptographic theorem gates are tracked in [issue #6](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/issues/6). A complete security proof is still **open**, irrespective of passing algebraic tests.

### Independent October 10 finite-difference adversarial pass

The [active manuscript](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), Section 4.1, now contains a theorem absent from the original 26-page SG-DIFRA paper: **each public ternary maximum-entropy fiber splits into $3^{d-1}$ affine three-point lines**. The exact source profile geometries therefore have publicly discoverable zero-sum triples, R1 **9** per 27-point fiber, R2 **27** per 81-point fiber, R3 **81** per 243-point fiber. [Executable reproducer](research-2028/attacks/ternary_affine_line_leakage.py) checks three independently randomized bases per original profile and exhaustively checks **all 19,683** ternary scalar tables for $(d,r)=(2,1)$ under a fixed coordinate direction. This is a proved property of the author's NCSG sampler and a future design filter, **not a break of the archived GF(1024) independent dense-label ciphertext layer**.

A hypothetical ternary *affine* assignment-to-label encryption would inherit a public weight-three relation, giving a three-symbol noisy-ciphertext zero-sum event gap $2(23/32)^3/3\approx0.247538$ at error rate $3/16$. Hence simply replacing the archived independent labels by affine NCSG-dependent labels is a *provably insecure repair*. NCSG-dependence **and** absence of public linear parity relations are both necessary constraints on future proposals, not sufficient conditions for IND-CPA security.

**Current disposition:** no secure replacement algorithm has been proved, three new profile security levels cannot be claimed, and full IND-CCA/QROM verification is open. Cryptographic security and a novel trapdoor cannot be established by repetition of the audit alone. EUROCRYPT 2027's 17 September 2026 submission deadline has passed; **EUROCRYPT 2028** remains the prospective target, subject to the actual call for papers.

**Second independent exact result:** Theorem 4.2 gives a closed-form first-moment line-count distinguisher for *public NCSG fibers versus uniform same-size subsets*. The source-vs-uniform expected number of three-point affine lines is (21 vs 12.14), (66 vs 39.05), (201 vs 120.02) for R1/R2/R3 geometries. The [stdlib attack script](research-2028/attacks/ternary_affine_line_leakage.py) includes 19,683-table exhaustive checking and fixed-seed 30+30 Monte Carlo comparisons per geometry. A public fiber-ensemble distinguisher does not break the archived KEM's dense-label ciphertext, nor establish a new secure KEM. The manuscript specifies the exact scope and proofs.

### Round 3 — fixed-field MDS-HBCE asymptotic counterexample (10 Oct 2026)

**New mathematical negative theorem, not a KEM-security proof:** The 2026 SG-DIFRA-MDS hidden GRS frame has M <= 1024 and u+1 <= 1024 because its field is permanently GF(1024) with distinct evaluation points. A uniform public-key attacker enumerates (u+1)-subsets and checks GF(1024) rank. A planted key always contains a rank-deficient subset. Under a polynomial-sized public key q and N growing linearly with security parameter lambda, the false-positive probability against the independent-uniform null key is negligible. The attacker costs O(q^1024 poly(N)): *asymptotically polynomial-time, but spectacularly impractical for the frozen parameters*. This contradicts an asymptotic PPT/QPT-hardness claim for the original fixed-field MDS-HBCE distribution in that growth regime.

The source profiles R1/R2/R3 require about 2^656.94 / 2^1136.78 / 2^1718.10 naive subset enumerations, before elimination. Those are **not** concrete attack success claims, security lower bounds, or a demonstrated key-recovery attack. The active NCSG-only primitive and its quantum IND-CCA proof **remain open**. The original GRS/LPN mechanism is retained as a historical research candidate only; no external standardized KEM is an ingredient. See [Round-3 attack script](research-2028/attacks/fixed_field_mds_hbce_ppt_break.py), [Theorem 9.1 in research manuscript](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), and [math proof ledger](research-2028/NCSG_ONLY_RESEARCH_STATUS.md).

### Round 4: finite-source NCSG geometric distinguisher — mathematically certified, not a KEM break

A new [Section 4.2 theorem and exact finite table](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md) proves **large finite event-probability gaps** between the original ternary maximum-entropy NCSG public fibers and uniformly sampled same-size subsets of $F_3^k$. From a *publicly enumerated fiber alone*, test if it contains three distinct **parallel** affine three-point lines. Every forced NCSG line has an independent uniform projective direction from an affine coset containing only $3^{k-d}$ possibilities; the result is a birthday-style direction collision. Exact occupancy counting lower-bounds source acceptance, while an exact ambient line-count first moment upper-bounds false positives under the uniform-subset null.

| Original source local geometry | Source acceptance $\ge$ | Uniform-subset false positive $\le$ | Certified difference $\ge$ |
|:--|--:|--:|--:|
| R1 $(k,d)=(5,3)$ | 0.5547368172 | 0.0069043849 | 0.5478324323 |
| R2 $(7,4)$ | 0.9470512035 | 0.0059101459 | 0.9411410576 |
| R3 $(9,5)$ | 0.9999123630 | 0.0026602674 | 0.9972520957 |

**Reproduction:** [Round-4 public fiber attack](research-2028/attacks/ternary_parallel_line_collision.py), including full $3^9=19{,}683$-table scalar exhaustion, exact rational probability arithmetic, 24 original and 24 random public fibers on each geometry, and a CI gate. An observer needs no hidden coordinate basis to execute the test.

**Security limitation:** The *archived* MDS-HBCE Plant and Null games share **the same NCSG public-fiber distribution**. Therefore this marginal statistic **does not distinguish KEM public-key games**, does not recover encrypted session keys, and does not attach any ternary row algebra to the independently sampled GF(1024) labels. The design's previously proven **cryptographic NCSG-removability**, the fixed-field assumption failure, lack of an original secure NCSG trapdoor and missing IND-CCA/QROM proof are **not fixed** by this result. R1/R2/R3 remain historical, uncertified parameter sets; no existing PQC KEM has been substituted as a component.

**Submission status:** EUROCRYPT 2027's 17 September 2026 AoE deadline is already past. The repo's prospective 2028 manuscript is an honestly labeled research draft rather than a formal verified original KEM. An adversarial geometric observation, however rigorous, must not be marketed as a standalone KEM construction or universally novel finite-field mathematics.

### Round 5 — full public KEM decryption of archived fixed-field construction

**New exact asymptotic negative result, stronger than a public-key distinguisher.** The original September 2026 SG-DIFRA-MDS cryptosystem over fixed GF(1024) uses a hidden $u$-dimensional GRS row space with $u<M\le1024$. Round 3 showed an asymptotic public rank-enumeration distinguisher; Round 5 demonstrates that rank enumeration lets an attacker **locate all planted public rows** and reconstruct the entire **secret bounded-distance bit decoder from only those rows**. Since the public code image has the exact GRS minimum distance, enumeration of its $u$-row information sets reproduces secret decoding for every received word, including malformed ones. Repeated-message decoding, deterministic re-encryption and shared-key derivation are then entirely public for every honestly accepted KEM ciphertext.

See [Round-5 complete mathematical proof, Section 9.2](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), [end-to-end executable GF(1024) test](research-2028/attacks/public_decapsulation_recovery.py), and [formal claim ledger](research-2028/NCSG_ONLY_RESEARCH_STATUS.md). The test verifies recovered planted-row sets, matching secret/public bit decisions and toy FO-style actual shared-key recovery. This is a **public confidentiality attack under polynomial-size keys and growing N**, not merely an assumption failure.

The **strict finite-security distinction** remains: naive planted-row search costs roughly 2^656.94, 2^1136.78 and 2^1718.10 subset checks on R1/R2/R3, and public decoding adds roughly 2^203.57, 2^307.12, 2^410.76 information-set checks. These astronomically infeasible *upper-work counts for one attack* are **not certified 128/192/256-bit security lower bounds**, do not exclude better quantum or classical attacks and do not demonstrate practical compromise of any frozen profile. The theorem is classical uniform-PPT only because the original fixed field makes its maximum combinatorial exponents absolute constants independent of the asymptotic security parameter.

**Unresolved:** This historical GRS/noisy-linear architecture does not supply the author's demanded original NCSG-essential trapdoor and no separate, correct IND-CCA-secure standalone NCSG-only KEM has been mathematically established. Merely increasing noise, input size, or adding secrecy rhetoric cannot fix a public code reconstruction. No borrowed standardized KEM was added. The EUROCRYPT 2027 deadline has already passed and the current named version is a research draft, not a conference-ready verified KEM.


### Round 6: recover supposedly hidden NCSG affine directions from PUBLIC finite differences

An exact new negative theorem and fully reproducible Python attack now show the 2026 original **ternary MaxEnt NCSG public predicate reveals its hidden affine-linearity direction subspace**, even when its coordinate matrices $A,B$, derivative direction $a$, and uniform potential table $Q_0$ are not provided to the attacker. The test uses only the *public* local truth table of $f$. Scan all directions $h$ to find those satisfying $f(x)+f(x+h)+f(x+2h)=0$ at **every public input $x$**. This recovers the $(k-d+1)$-dimensional subspace $V=B^{-1}(\mathbb F_3^{k-d}\times\langle a\rangle)$, except with exact upper-bounded source-sampling failure probability $(3^k-3^{k-d+1})3^{-2(k-d)3^{d-2}}$.

| Original geometry | Guaranteed hidden subspace dimension | Exact failure probability upper bound |
|:--|--:|--:|
| SGD-R1 $(k,d)=(5,3)$ | 3 | $8/19683\approx4.06442\cdot10^{-4}$ |
| SGD-R2 $(7,4)$ | 4 | $3.62169\cdot10^{-23}$ |
| SGD-R3 $(9,5)$ | 5 | $1.70023\cdot10^{-99}$ |

Proof: [research manuscript, Theorem 4.5](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.md), [public-only attack and four test suites](research-2028/attacks/public_second_difference_subspace_recovery.py), [rigorous claims/proof ledger](research-2028/NCSG_ONLY_RESEARCH_STATUS.md). The CI checks actual recovery for all three local geometries, independent finite-field ranks 2/6/18/54, exact rational source-failure bounds, and 19,683 fully enumerated toy potential tables.

**Critical boundary:** The runtime is polynomial in the *explicit public truth-table length* $3^k$ and exponential in succinct $k$. This **does not directly decrypt** the original independently labeled GF(1024) ciphertexts, recover the whole secret basis $B$ or global incidence witness, or establish generic IND-CCA insecurity of a new scheme. It does prove that a redesign relying solely on the original locally concealed coordinate space cannot treat that space as a cryptographic trapdoor when full public evaluation is feasible. Historical Round-5 hidden-GRS KEM confidentiality fails separately under its own asymptotic scaling.

**Security and submission:** The code and math were upgraded, **not** the unproved cryptographic hardness assumption. A complete original NCSG-essential KEM with independently established IND-CCA/QROM security and vetted post-quantum cost bounds does not yet exist in this repository. The historical R1/R2/R3 parameter identifiers cannot be certified secure from local entropy, NP-completeness or these negative results. No existing standardized KEM has been substituted. EUROCRYPT 2027's September 17, 2026 AoE paper deadline has passed; the current credited document remains a prospective research draft, not a formally secure conference submission.


### Round 7 — Round 6 was NOT a secure redesign; exact public inversion of every original local NCSG target

**Security-critical clarification:** Round 6 found and proved a publicly recoverable coordinate subspace. That research had **not** replaced the vulnerable original MaxEnt local function with a secure KEM. Round 7 exposes an even stronger structural reason why an original local NCSG derivative predicate **cannot be a secret one-way trapdoor at these publicly enumerated sizes**.

**Theorem 4.6 (unconditional, not a heuristic):** From the public map $f(x)=Au_L+\Delta_aQ_0(u_R)$ with hidden invertible matrices $A,B$, compute public constant-shift directions $C(f)=\{h:f(x+h)-f(x)\text{ is constant over }x\}$. The publicly readable increment map $c_f(h)=f(h)-f(0)$ is linear and **onto the entire output space** for every possible $Q_0$: the hidden left-block subspace $B^{-1}(\mathbb F_3^r\times\{0\})$ maps bijectively onto $\mathbb F_3^r$ through $A$. Find $r$ public shifts with independent increments; for **any** target $t$, solve a public $r$-dimensional system and output a satisfying local assignment. This succeeds with probability exactly **one**, not just high probability. Cost is polynomial in the **explicit $3^k$-entry local public table**, not polynomial in the number $k$ of inputs of a succinct circuit.

**Theorem 4.7 (stronger coordinate exposure):** With the source's uniform potential sampler, the full constant-shift space agrees with the original hidden left shift subspace except with probability bounded by $4.25033449\cdot10^{-7}$ for R1, $3.28803091\cdot10^{-36}$ for R2 and $3.39401302\cdot10^{-151}$ for R3. This rank calculation is verified independently. **The unconditional local preimage attack does not depend on this probability bound.**

**Executable reproduction:** [Round 7 public inversion adversary](research-2028/attacks/public_first_difference_local_inversion.py) checks *all* 9/27/81 source output targets, R1/R2 constant shift additivity, exact operator ranks and all 19,683 small potential tables. The source code is wired into the mandatory CI mathematical regressions, and both the [Word](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.docx) and [PDF](manuscript/SG_DIFRA_EUROCRYPT_2028_RESEARCH_DRAFT.pdf) contain the complete new proofs and design-rejection verdict. The [proof/status ledger](research-2028/NCSG_ONLY_RESEARCH_STATUS.md) preserves separate threat models for local CSP inversion, old dense-label ciphertext security and full IND-CCA KEM security.

**No invented "fix":** The original vulnerable local predicate is now explicitly treated as a **rejected cryptographic trapdoor**, while its valid mathematical properties remain documented for research. A completely different, original **global NCSG-essential** trapdoor and encryption mechanism must be specified and cryptanalysed before any post-quantum IND-CCA claim. Solving a *single* public local predicate is not the same as solving overlapping global NCSG constraints. **Round 8 qualifies this boundary:** overlapping constraints with public low-width incidence also admit polynomial-time public witness recovery; no claim is made for every possible high-width global instance. The old GF(1024) archival encryption was separately broken asymptotically in Round 5; the original local predicate's mathematical results do not rescue it. The three historic profiles remain *uncertified*, and no standardized KEM has been incorporated.

The requested "unbreakable" property cannot be certified by running finite test suites or proving worst-case NP-completeness. A credible cryptographic security theorem must first state a precise average-case assumption or reduction and quantify resources, failure probabilities, side channels, and classical/quantum adversaries. This repository is **research**, not a security-certified deployed KEM.
