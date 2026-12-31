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
