# Object trace composition with the prefilled provider

Run `sh check.sh` here using the same Linux x86-64 tools as the [core analysis](../trace/README.md). [Report.txt](Report.txt) pins the objects, source premises and generated Lean modules. [CHECKS.txt](CHECKS.txt) records the kernel replay. The callback assumption here is specific to a prefilled exchange. Ordinary API users who provide a different callback need the separate [core](../trace/) and [checked](../checked-trace/) contracts.

[link.py](link.py) rebuilds the five core translation units and the checked and tape interfaces at GCC 14.2 `-O3` with and without `CH_SMALL`. For each build it constructs a single numbered call table with **53 function graphs**. This includes all 45 emitted core functions, three checked wrappers and five tape functions. Inlined bodies belong to their callers. Both indirect entropy calls are assigned to the graph for `tape_read`. Lean checks the edge predicates, entry argument masks, instruction dependency invariants, fixed spill layouts where present, and a nested trace theorem for each complete table. The tape object bytes are identical across the two configurations.

| Tape routine | Reached instructions | Edges | Conditional jumps | Explicit address sites |
| --- | ---: | ---: | ---: | ---: |
| `tape_read` | 25 | 28 | 3 | 7 |
| `ch_tape_keygen_bytes` | 13 | 14 | 1 | 1 |
| `ch_tape_encaps_bytes` | 15 | 16 | 1 | 1 |
| `ch_tape_keygen` | 80 | 89 | 9 | 7 |
| `ch_tape_encaps` | 80 | 89 | 9 | 9 |

The two RIP-relative instructions that load the callback address must encode the exact local address of `tape_read` at offset zero. The decoder checks their opcodes, destinations and signed displacements. Each path into the wrapper call is checked for the expected cursor and callback register preparation. The right shift of the message length by 56 has a defined zero flag. The other flags from this shift are conservatively unknown. [Cursor.lean](Cursor.lean) proves the size guards as natural-number inequalities, the preservation of the cursor end across arbitrary requests, failure stability, and the complete read schedule for every positive width and any number of equal-width requests.

The 11 tape source premises in each build cover the provider's three cursor fields, the four profile lookup statuses, two size fields and the remaining-byte count at the two checked call returns. No equality of the payload bytes is required. The tape buffer must be live, initialized, disjoint and correctly sized. Address arithmetic must be defined and nonwrapping. Invocation of the checked wrapper must preserve the callback identity, provide it the indicated state, and update that state according to the reader contract. The initial branches and cursor addresses must depend only on public inputs. The [source checks](../../tape/) and [source graph](../source-flow/) give separate evidence.

The [nested trace theorem](../trace/Nested.lean) assumes a runtime matching the graph, including faithful lifting of instruction effects and the specified child calls. The decoder, compiler annotations, call and memory summaries, ABI, linker behavior, external copy/fill routines and other [core model assumptions](../trace/README.md) remain in the trust boundary. This analysis covers individual translation units and their modeled composition. It does not certify the separately optimized amalgamation, every linked executable, compiler, ISA, platform, or physical timing.
