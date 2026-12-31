# From limb arrays to Chord message arithmetic

[ApplyPad.lean](ApplyPad.lean) proves `Chord.C90.ZWords.pad_roundtrip`. For canonical input arrays and the action agreements below, sender and recipient derive identical **full-capacity digit arrays**. Applying the sender's translation and the recipient's inverse translation returns the original pair of arrays exactly.

This result connects the [limb arithmetic](../limbs/README.md) with the actual [Lean Chord specification](../../../assurance/formal/Chord.lean). It covers the modeled arithmetic inside `apply_pad`. It does not establish that the C isogeny action produces the required coefficients or that a call succeeds.

## The representation

For an odd modulus $p=2h+1$, an active list $x$ represents $a$ in the Chord ring when it has $n$ legal digits, its packed value is below $p$, and its value in the ring is $B^n a$. The active digits use little-endian order. A folded message digit uses all $\mathrm{cap}$ limbs, including leading zeroes, and has ordinary integer value in $[0,h]$.

| File | Result |
|---|---|
| [MontBridge.lean](MontBridge.lean) | Montgomery entry, exit, addition, subtraction, multiplication and halving preserve the relation to `Chord.R h`. Halving agrees with `Chord.half` through the specification's `inv_two`. |
| [FoldBridge.lean](FoldBridge.lean) | Multiplication by ordinary one normalizes the coefficient. Subtracting from $p$ and selecting the smaller full integer implements `Chord.fold`. When the normalized value is zero the other candidate is $p$ and the selection returns zero. |
| [Translation.lean](Translation.lean) | The integer addition, borrow, selection and subtraction sequences agree with addition and subtraction in `Chord.Digit h`. The two-coordinate operation is a left inverse on full lists. |
| [ApplyPad.lean](ApplyPad.lean) | Conversion of the peer, sign handling, the two halves, folding and the sender/recipient routes agree with `Chord.mid`, `Chord.chord`, `Chord.T4_sender` and `Chord.T4_receiver`. |
| [Concrete.lean](Concrete.lean) | Constructs canonical array witnesses for every field element, message digit and message. `concreteFields` instantiates tiny, 128, 192 and 256 on the three tested layouts from the certified profile records. |

The two `ActionAt` hypotheses are explicit. For a party using action $g$ and peer digit $u$, the supplied array function must agree with the abstract action at $\operatorname{lift}(u)$ and $-\operatorname{lift}(u)$. The abstract action also satisfies the composition and twist identities required by `Chord.Action`. The theorem does not posit a result for a failed C action.

## Source checks

[check-c.py](check-c.py) pins both C sources and copies exact fragments from [chord.c](../../chord.c) and [field.c](../../field.c). [pad.c](pad.c) has five entry points.

| Driver | Checked behavior |
|---|---|
| `route` | `ch_sqr`, `ch_mont` and `ch_norm` each call a recording replacement for `ch_mul` with the intended operands and output. |
| `fold` | The actual fold control and integer helpers select the same value as low subtraction followed by comparison and masked selection. The multiplication inside normalization returns an arbitrary recorded array. |
| `apply`, `undo` | Both branches of the original `translate` run with arbitrary full arrays and match the lower-level scans and selection rules. |
| `path` | Recording replacements check argument roles and order in the original `apply_pad`, including the sender-only negation, both coordinates, direction of translation and combination of Boolean success codes. The action and arithmetic calls are abstracted at this boundary. |

The Lean array definitions correspond to these C postconditions by manual inspection. This is a compositional verification record with explicit cutpoints. It does not include a verified C-to-Lean translator, a proof of compiled execution, hash security, the KEM's complete success probability or a security reduction.

The [solver manifest](results/checks.tsv) records 15 successful calls and 1,158 property instances. The [full solver output](results/properties.txt) retains each property. [Native results](results/native.txt) include the digests of the five extracted fragments and 8,192 iterations of the five drivers for each host limb width.

## Replay

The [Lean report](CHECKS.txt) includes the core arithmetic replay, the upstream Chord axiom reports, all 43 local theorem reports and three additional definitions. The script uses the Lean 4.19.0 Mathlib project under `assurance/formal`. Install that project's pinned dependencies and build its Mathlib imports first. With the dependencies available, run from this directory.

```sh
sh check-lean.sh > /tmp/chord-zmod.txt
diff -u CHECKS.txt /tmp/chord-zmod.txt
```

For the C replay use the same tools, i386 headers and optional environment variables as the [core arithmetic replay](../limbs/README.md). The host C90 fixtures compile with pedantic errors and warnings treated as errors. CBMC runs with unwinding assertions, array bounds, pointer and pointer-overflow checks, signed overflow, division by zero and undefined shift checks on LP64, ILP32 and LP64 with small limbs.

```sh
out=$(mktemp -d)
python3 -IBS check-c.py "$out"
sha256sum -c "$out/sources.sha256"
diff -ur results "$out"
```

The `--native-only` option after the output directory runs the deterministic C90 fixtures without CBMC. Fixture samples do not establish exhaustive equivalence. Solver property counts include repeated checks and are not counts of independent claims.

## Public loop progress

[Scan.lean](Scan.lean) interprets the [WP progress contracts](../deductive/progress.py) using active Montgomery limbs. Decoding multiplies by ordinary one. On a represented input the packed integer vanishes exactly when the decoded value vanishes. Adding represented one increments the decoded value and wraps to zero at the last residue. Starting with the sum of two represented units, the natural distance is $p-2$. Each nonterminal update decreases that distance by exactly one. This argument places a finite bound on the number of increments under the helper contracts. It supplies no practical running-time guarantee.
