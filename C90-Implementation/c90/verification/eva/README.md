# Frama-C Eva analysis

The saved reports cover 12 C entry points × 3 full profiles × 2 limb configurations. They were run in three batches on the same entry.c and amalgamated C90 library. The [driver](run.sh) uses the default x86-64 machine model of Debian Frama-C 25.0-beta (Manganese). Run `sh run.sh` with Frama-C Eva on PATH. The cases can also be run in the original groups.

```sh
CASES="integers field product order wire byte_ops" sh run.sh
CASES="group squeeze transcript parameter" sh run.sh
CASES="read_digit encode" sh run.sh
```

| Report | Covered calls |
| --- | --- |
| [Core](core.txt) | Fixed-capacity integer operations, field arithmetic, translation, Montgomery product with in-place and distinct outputs, order bound, byte read/write, exponent extraction, comparison, masked selection, keeping and clearing |
| [Group and hashes](group-hash.txt) | Projective start, doubling, differential addition, SHAKE256, G/H framing and batch parameter generation |
| [Radix operations](wire.txt) | Append and quotient/remainder on message and ciphertext widths. The analyzer uses the octagon domain in addition to Cvalue here |

The harness includes the complete amalgamation. Inputs and context fields start as unknown initialized data, except for fixed dimensions, profile, salt length and the leading limb and padding of the modulus. The context shape is supplied directly. The harness allocates caller objects, uses the indicated sizes and alias relationships, and constrains small public divisors. No user-supplied replacement for a KEM function is used in the analyzed calls. The analyzer supplies its standard library and built-in models.

The script requires normal analysis completion, zero generated alarms and all reached logical properties proved. The three logs contain the summary lines. The recorded installation loaded Server and Eva explicitly from an unpacked Debian package. Optional Scope and Inout plugins were absent, which generated warnings about redundant alarms and possible loss of precision. The logs omit general tool progress and warnings. An earlier low-precision exploratory pass reported alarms in loops. The saved settings increase the precision and enable additional relational reasoning for the byte loops. The source operations were retained.

These results concern runtime errors as modeled by Eva in the specified calls. They do not cover the whole KEM call graph, arbitrary callers, callback code, incorrect parameter initialization, timing, all ABIs, termination or functional correctness of the arithmetic. For these runs `CH_SMALL` changes digit width on LP64.
