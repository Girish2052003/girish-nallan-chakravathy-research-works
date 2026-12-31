# Internal pointer arguments

These certificates address the caller's share of the [load bounds](../README.md) for the two pinned Linux x86-64 System V builds. They cover the physical extent of storage behind pointer arguments, including the seventh argument of `collect`. Each call site can pass several pointers. The results require valid caller objects, the decoded register and stack effects and the delivery of the recorded arguments. They leave initialized contents, access permissions and aliasing as separate obligations.

| Static coverage | 32-bit limbs | 16-bit limbs |
|---|---:|---:|
| Internal calls and tail transfers | 296 | 296 |
| Pointer parameters with fixed capacities | 730 | 730 |
| Pointer parameters with varying capacities | 66 | 66 |
| Length and location cases for the latter | 523 | 523 |
| Argument-based read descriptors with a fixed capacity | 679 | 689 |
| Argument-based read descriptors with a varying capacity | 469 | 469 |

Run `./check.sh` here on the toolchain in the [parent instructions](../README.md). The parent replay already calls this check. A standalone run checks the pinned parent data and rebuilds the objects and local certificates. It does not rerun the previous analyses that produced those input tables. To retain the generated source, use a fresh directory.

```sh
out=$(mktemp -d)
python3 -IBS check_args.py "$out" > "$out/Report.txt"
./proofs.sh "$out" > "$out/CHECKS.txt"
```

[Report.txt](Report.txt) pins the object and generated proof digests. [CHECKS.txt](CHECKS.txt) reports the Lean version and axiom dependencies. [Calls.tsv](Calls.tsv) enumerates all direct internal transfers. PCs are hexadecimal offsets, arguments are zero-based, and stack coordinates are signed offsets from caller entry RSP. The Lean representation adds 65,536 to stack coordinates. Windows are half open and possible starting offsets are inclusive.

## Signatures

[Signature.tsv](Signature.tsv) lists all 45 functions per build. [signatures.py](signatures.py) records the correspondence to source-level objects. The pointer positions must match the [earlier register contracts](../../trace/provenance.py). A zero reservation in this table means the fixed-width pass has no obligation for that argument.

| Code | Storage contract |
|---|---|
| `C` | A complete context of 1,376 or 1,360 bytes |
| `N` | One number of 132 or 130 bytes |
| `P` | Two adjacent numbers, as in a point, curve or pair |
| `E`, `F` | The 131-byte exponent or seen allocation, including possible unused bytes |
| `L` | The 400-byte SHAKE state |
| `K`, `Z` | A 32-byte shared key or size record |
| `b`, `t`, `s` | Profile-specific public key, ciphertext or secret key |
| `a`, `i` | An active radix buffer or recursive array of 32-bit indices |
| `r`, `w` | Input or output byte spans with a length argument |
| `x`, `-` | External provider or state pointer, or a scalar |

## Fixed-size transfer

[Passed.tsv](Passed.tsv) gives every fixed-size pointer position. Of the 730 per build, 479 use local stack addresses and the remaining 251 derive from incoming pointers. The `output` label means the helper may write through that argument. Such an argument can also be read. The check reserves the entire object either way.

The [extractor](check_args.py) recovers 702 fixed-size pointer positions with the original affine analysis. For the other 28, [action.py](action.py) uses the loop interpreter at 14 action calls with the production counts 75, 104 and 131. Each moving address has two starts. The interpreter checks the enclosing arrays of field elements and points and takes the interval hull. It cross-checks two of the destinations against the [paired loop analysis](../../trace/pairproof.py).

A transfer from the caller stack must fit between the current RSP, adjusted for outgoing stack arguments and any reserved spills, and the saved registers. API context accesses use the context itself or one of its exact number members. Other local arguments use either a named array or the general local-storage region. A tail transfer cannot pass a local address in the model. Incoming object projections must respect the signatures, including exact member positions for components of a pair and for numbers in a context.

[Arguments.lean](Arguments.lean) checks that the argument list of each site covers every positive-width formal parameter of its target. It proves that the supplied start and size fit the selected subregion and the enclosing stack or incoming-argument window. `Delivered` requires that each actual target pointer come from that source and an admitted displacement. Given validity of the caller's fixed-size arguments and its stack region, `establish` proves validity of all target fixed-size argument extents, with no 64-bit address wrap. `nested` propagates this along any finite chain of modeled activations. `admitted` then proves availability of the selected bytes for every covered read in [Operands.tsv](Operands.tsv). The generated proof coalesces identical descriptors into 490 and 500 distinct spans respectively.

## Varying sizes

[Variable.tsv](Variable.tsv) lists the other 66 pointer positions per build. A dash in a position column means the early affine pass did not supply a single value. [Cases.tsv](Cases.tsv) records their resolved cases. [variable.py](variable.py) obtains the active displacements and lengths from these sources.

| Source | Cases per build |
|---|---:|
| Fixed-length stack wipes recovered from instruction immediates | 27 |
| [Write bands](../../ranges/Bands.tsv) for byte outputs, wipes and radix buffers | 81 |
| [Read bounds](../Bounds.tsv) for byte sources at `ch_read` and `ch_shake` | 18 |
| Public-key arguments to `encrypt`, using the same profile at both ends | 6 |
| Initial `collect` calls at each populated array length 1 through 131 | 131 |
| [Recursive slice transfers](../../ranges/Slices.tsv) | 260 |

[Variable.lean](Variable.lean) checks the conditional storage extent of each case. `Capacity` starts from a valid supplied argument or a valid stack window. It supports forwarding an incoming pointer through a subwindow when the incoming capacity covers the required enclosing span. Each step retains the profile or length precondition of the applicable case. `from_fixed` allows the previous fixed-width result to supply the initial capacity. `supports` proves validity of each offered prefix. `variable_reads` covers the bytes read when the active supplied capacity is at least the requirement recorded in [Sized.tsv](Sized.tsv).

Of the 469 variable descriptors per build, 48 concern API inputs, 296 have widths found in the direct call cases, and 125 are additional `ch_read` lengths explored in the load model. These last lengths have a conditional proof for a supplied input of sufficient capacity. They are outside the observed internal requests. Matching a width in a table alone does not establish that the actual execution selects that case.

## Conditions on use

The extraction, caller shape and activation hypotheses are part of the proof boundary. In particular these results assume that the actual callee receives the identified pointer and length, that the applicable profile and active count agree across the transfer, and that stack and object storage remain live at the relevant times. The abstract availability predicate in the nesting theorem is stable across the modeled path. It must describe the real memory for the chosen application. The original alias, ABI, alignment, data-initialization, register-effect, external behavior and read-model assumptions still apply. The proofs do not establish C subobject validity, lifetime, absence of faults, secrecy of pointed-to data or full execution refinement.
