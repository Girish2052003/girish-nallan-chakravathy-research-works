# Source provenance

This directory is a reconstruction of the bounded SG-DIFRA Chord KEM v1 work. The previous working directory and its ZIP files were unavailable during publication. The repository at [8a3a58d](https://github.com/Girish2052003/girish-nallan-chakravathy-research-works/tree/8a3a58dc89c068ab807da6901300ffc2d54de6c1/research-isogenies/round18) supplied the specification, public vectors, independent small-field oracle and Python reference. The reconstruction also uses surviving C and Lean text and recorded digests. Source changes can affect memory safety, code generation, timing and proof applicability even when wire bytes agree.

## What can be compared

[Previous C digests](evidence/previous-c90.sha256) are the available earlier values. To reproduce the comparison, run the following command here. It **should fail** for the listed differences. The check is separate from tests of the current code.

```sh
sha256sum -c evidence/previous-c90.sha256
```

| Compared artifact | Outcome |
| --- | --- |
| `internal.h` and `point.c` | Match the earlier recorded SHA-256 values |
| `action.c`, `chord.c`, `chord.h`, `field.c`, `shake.c` and `shake.h` | Different digests |
| `single/chord_bounded.c` | Regenerated, different digest |
| Earlier Lean tree, reports, archives and manuscript | Full original files unavailable for byte comparison |

The earlier `Chord-v1-C90-extended.zip` had recorded SHA-256 `3590ac2d880f27c0b3d0fc6b5d9079209b39c760832e00feef7e5750909d4910`. Its contents cannot be inferred from that digest. The earlier unbounded build, separate historical ZIPs and review PDF are outside this reconstruction. Original signed or independently archived copies would be needed to establish those identities.

## Prior evidence and its limits

The previous work reported 101 mathematical and 413 C-related Lean dependency reports, 26,478 CBMC properties, 66 plus 6 conditional Frama-C Eva cases, and a binary analysis covering 72 procedures and 4,239 instructions. Those figures are historical reference points only. A dependency report lists the logical axioms for a declaration. A solver property is an obligation in a particular harness. Neither count measures how completely a system is verified. Previous binaries, configurations, scripts and logs cannot certify these sources. Only results tied to the files in this tree are evidence for this revision.

The reproducibility target for the KEM is equality of the serialized public and private keys, ciphertext and shared key with the checked-in test fixtures. Those comparisons concern particular public test inputs. They do not establish identity of all behaviors, C sources, proofs or machine code.

## Baseline comparison at 58098b4

| Earlier reference point | Evidence from this tree |
| --- | --- |
| Three published full-size fixtures | All four outputs matched for each profile. The cases use public secret-key and message tapes |
| 9,107,280 affine scalar comparisons per width | Repeated and passed for both widths |
| 110,592 small-field action comparisons per width | Repeated and passed for both widths |
| 33 observed action calls and 68,508 visits | The reconstructed probe reproduced the counts. Lean checked each recorded pass and replay statement. Original trace bytes were unavailable |
| 72 Eva analyses | 72 fresh zero-alarm entry point runs. The harnesses and scope differ |
| Prior CBMC property total | 40 new runs across two ABIs, with 6,689 properties reported by CBMC. The larger historical set is unavailable. Some expanded arithmetic experiments remain unresolved |
| Earlier instruction analysis | Two pinned scalar object sets with 66 analyzed functions per configuration and six public routines excluded. The detailed review records conditional branch refinements and assumptions |
| Earlier Lean tree | 51 Lean source files rechecked. The baseline inventory had 374 explicit dependency requests and 123 additional helper reports across the separate builds. These counts do not imply identity with, or coverage of, the earlier theorem set |

## Subsequent verification

The [current inventory](evidence/inventory.txt) includes the later theorem reports and solver checks. Subsequent commits add a [C90 checked interface](c90/checked/README.md), [classical games](assurance/easycrypt/README.md), [distribution laws](assurance/distributions/README.md), [arithmetic](c90/verification/limbs/README.md), [public order arguments](c90/verification/validation/README.md) and [optimized object analysis](c90/verification/trace/README.md). The [review manuscript](review/Chord-v1-review.pdf) describes the baseline. Its counts predate these additions. The [verification supplement](review/Chord-v1-supplement.pdf) covers the new results and their assumptions. The baseline C source digests and historical comparison remain unchanged.

See the [replay guide](REPLAY.md), [results index](evidence/README.md) and [assumption register](ASSUMPTIONS.md). No earlier verification status was copied to the current source by default.
