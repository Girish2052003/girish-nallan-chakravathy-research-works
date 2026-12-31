# Contribution and attribution register

The proposal under review is **Chord**, the one-cell construction with an ordered pair of folded coordinates. The [Round 18 comparison](../research-isogenies/round18/RELATED.md) also discusses Cycle, a different construction in the same repository. The following classification is specific to Chord.

| Ingredient | Classification | Reason and source |
| --- | --- | --- |
| Commutative isogeny action, ideal directions, Montgomery coefficient and base | Inherited | Castryck, Lange, Martindale, Panny and Renes, [CSIDH](https://joostrenes.nl/publications/csidh.pdf), especially the group action and coefficient representation |
| Inverse action via quadratic twist | Established | [A note on key control in CSIDH](https://eprint.iacr.org/2022/847) and group-action protocols using twists |
| Sign classes and the unordered pair of sum and difference | Established | Chalcraft and Fryers, [Kummer structures](https://arxiv.org/abs/0806.0409), opening definition. This is a structural precedent for the sign ambiguity |
| Multiple action evaluations and key encapsulation from actions | Established | Duman et al., [Group Action Key Encapsulation and Non-Interactive Key Exchange in the QROM](https://eprint.iacr.org/2022/1230). Existing results have protocol-specific premises |
| The linear midpoint and half-difference map, followed by canonical folding | Elementary identities proved for this specification | [T1–T3](assurance/standalone/Chord.lean) prove the exact equivalence under exchanging the two endpoints and simultaneously negating both. These operations are on field representatives after action evaluation |
| Ordered two-digit target, recipient sign convention, generated prediction experiment and use in Chord | Proposed combination, priority unresolved | [The specification](../research-isogenies/round18/CHORD.md) fixes the order and packing. The label “proposed” records the local design choice |
| Explicit rejection and ideal-oracle reduction | Inherited | Fujisaki–Okamoto family. Hövelmanns, Hülsing and Majenz, [Failing gracefully](https://arxiv.org/abs/2203.10182), Corollaries 2 and 8. Application to this implementation is conditional |
| SHAKE256 | Standardized primitive | [NIST FIPS 202](https://doi.org/10.6028/NIST.FIPS.202). Local code and cross-checks have no independent certification |
| Bounded evaluator, checks and Lean evidence | Implementation and verification work | Claims are limited to the exact sources, theorems, hypotheses and tool results identified here |

This is a focused comparison using the cited sources and the existing Round 18 bibliography. It does not establish first publication, independent invention, exhaustive coverage of the literature or legal clearance.

## Separate screening record

The repository also contains a [literature screening archive](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/blob/f0056eb2b49f6fe5f01fd07711efd51fd7ba506b/SG-DIFRA-Chord-v1-Literature-Review.zip). Its CSV has 1,010,000 `Paper` rows and 48 `Focus note` rows. The count of distinct identifiers prefixed `arXiv:` in the ID column is 1,010,000. These are counts of records in the supplied archive. The guide distinguishes automated comparisons from individual readings. The counts do not establish completeness of retrieval, accuracy of each comparison, priority or independent peer review.
