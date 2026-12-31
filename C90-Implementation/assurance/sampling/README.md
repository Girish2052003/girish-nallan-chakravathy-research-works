# Counting finite sampling tapes

Run `sh check.sh` with Lean 4.19.0. [Selection.lean](Selection.lean) gives explicit pairs of inverse maps, so the results also apply to uniform counting on finite sets.

* `lowSymbols` matches every preimage of a low symbol `a < m` in `[0,k*m)` to exactly one element of `[0,k)`. Taking `m` to be a power of two models discarding surplus high bits.
* `exchange` matches tapes selecting any eligible `x` to tapes selecting any eligible `y` by transposing the two on every draw. Each tape has fixed length `n`. The involution preserves the position of the first accepted entry.
* `failures` matches unsuccessful tapes to lists of the same length over the rejected alphabet. Thus with `r` rejected symbols out of `m` equally likely independent symbols and `n` draws the exhaustion probability is `(r/m)^n`. Conditional on a hit, the first accepted symbol is uniform over the eligible alphabet.

Apply this to the 256-draw message pool after masking. For the two-draw key pool the eligible values are secret tapes giving nonzero public coefficients under the ideal action. Their images under the public-key map need not be evenly distributed. Entropy failure and failure of the action schedule are additional events outside these bijections. Conditioning on execution success can change the distribution.
