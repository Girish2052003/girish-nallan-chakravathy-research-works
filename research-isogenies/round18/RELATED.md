# What Round 18 adds and what it inherits

**Proposal.** Use two ordered sign classes per party, evaluate the sum and difference in every cell, keep the product of the four signed differences along with the elementary symmetric data, and challenge this polynomial at a public field point. The result masks a uniform field element. The specific generated prediction experiment and its use in this KEM are the proposed contribution. The construction uses a known isogeny group action. Establishing priority for this exact combination remains open.

## Prior work considered

| Topic | Prior result | Boundary for this proposal |
|---|---|---|
| Group action | Castryck, Lange, Martindale, Panny and Renes, [CSIDH](https://joostrenes.nl/publications/csidh.pdf), Theorem 7, Proposition 8 and Algorithms 1–3 | The abelian action, small-prime ideal representation, curve model, validation method and key agreement principle are established. |
| Quotients by signs | Chalcraft and Fryers, [Kummer structures](https://arxiv.org/pdf/0806.0409), opening definition | Given two sign classes, the unordered sum and difference is already a Kummer operation. |
| Action and twist | [Password-Authenticated Key Exchange from Group Actions](https://casa.rub.de/en/research/publications/detail/password-authenticated-key-exchange-from-group-actions) and Sanso, [A note on key control in CSIDH](https://eprint.iacr.org/2022/847.pdf), Lemma 2.1 and Section 4 | The inverse action from twisting, and using two action outputs in a common key, predate this proposal. |
| Multiple actions | Duman et al., [Group Action Key Encapsulation and Non-Interactive Key Exchange in the QROM](https://eprint.iacr.org/2022/1230), Figures 12–13 and Section 6 | Their twinned noninteractive protocol already computes all pairwise actions. Their security results concern their specified protocols. |
| Signs on edges | Zaslavsky, [Petersen Signed Graphs](https://people.math.binghamton.edu/zaslav/Tpapers/petersen.pdf#page=8), switching equivalence | Vertex switches preserve products of signs on cycles. The rectangle proof specializes this familiar principle and includes repeated cell values. |
| KEM transformation | Hövelmanns, Hülsing and Majenz, [Failing gracefully](https://arxiv.org/abs/2203.10182), Corollaries 2 and 8 | Explicit-rejection Fujisaki–Okamoto and the security bounds are inherited. This round verifies their prerequisites for the specified encryption and prediction experiment. |

The focused search covered group-action KEMs, CSIDH with twists, simultaneous actions, Kummer quotients, signed-graph switching and polynomial invariants. None of the sources in the table identified the exact challenge polynomial and KEM together. This is a limited comparison. It cannot certify originality, patent clearance or independence of the underlying computational problem.

## Family classification

The [previous standalone construction](../../research-2028/round17/README.md) relies on a ternary decoding distribution. The present experiment changes the mathematical platform. It uses no lattice encryption, error-correcting code decoder or other KEM as a component. SHAKE256 serves as a conventional hash primitive. The link to the earlier differential research is the use of differences. The earlier theorems do not provide this scheme's security.

Here the excluded standardization families mean those of NIST's standardized or selected post-quantum KEMs, ML-KEM and HQC. See the [NIST project status](https://csrc.nist.gov/projects/post-quantum-cryptography). Isogenies have appeared in the broader standardization process, including SIKE in [NIST's fourth round](https://csrc.nist.gov/pubs/ir/8545/final). This construction uses CSIDH-style commuting actions and contains no SIKE key, public torsion images or SIKE encapsulation. It would fall outside a stricter requirement excluding every mathematical field ever represented by any submission.
