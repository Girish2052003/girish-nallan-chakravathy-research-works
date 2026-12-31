# Montgomery arithmetic and C context records

Run `sh check.sh` with Lean 4.19.0, a C90 compiler on an LP64 host and the neighboring `assurance/standalone` sources. The replay builds the C context exporter twice, checks the output byte for byte against [Observed.lean](Observed.lean), then checks the Lean files in a clean directory. Run `sh check.sh --export` to inspect the generated declarations without changing the saved record.

[Montgomery.lean](Montgomery.lean) proves that a digit product, accumulator digit and carry fit in a double-width word. It proves the exact integer value of a little-endian multiply-add scan, low-word cancellation under the negative-inverse condition, and the bound `t < 2p` after each outer iteration. For a list of base-`B` digits representing `x`, and `y < p`, the canonical result `r` satisfies

$$0 \le r < p, \qquad B^{|xs|} r \equiv xy \pmod p.$$

[Context.lean](Context.lean) supplies the factor hypothesis for any context satisfying its Boolean check. The eight observed instances cover tiny and the three full profiles on both limb widths. The check compares the actual degree lists, modulus, order, folded base, byte dimensions, salt length, limb capacity, constants for `R`, `2R` and `R²` modulo `p`, and the Montgomery factor against the Lean formulas.

The natural-number model uses exact digit operations. It does not interpret the C compiler, pointers, runtime aliasing or every assignment in `ch_mul`. The exporter is an observation of initialized structures on the tested host. These results do not prove all C executions implement the abstract recurrence.
