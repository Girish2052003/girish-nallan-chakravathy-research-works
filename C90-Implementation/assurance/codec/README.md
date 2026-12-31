# Byte accumulator proofs for Chord v1

Run `sh check.sh` here with Lean 4.19.0. The script first builds the four required modules from [the standalone specification](../standalone/README.md), then checks the five modules here in a fresh directory. [CHECKS.txt](CHECKS.txt) records the replay.

The code models the operations of `append`, `pop`, `message`, ciphertext packing and `unpack` in [chord.c](../../c90/chord.c). The proof works with finite bytes, lists and natural numbers. The byte order on the wire is big-endian.

## What was proved

* [Append.lean](Append.lean) processes the least significant byte first. Each row accumulates one multiplier product, an output byte and a carry. Their sum is at most 65,535 and the next carry fits in a byte. At the end of the multiplier the remaining row propagates only carry. The proof tracks discarded high bytes, giving exact modular arithmetic for any fixed width and ordinary multiply-add when the answer fits.
* [Pop.lean](Pop.lean) models the quotient loop in most-significant-bit order. After the first `k` bits of a byte, the quotient is less than `2^k` and the remainder is below the positive radix. Each shift is below twice the radix, so one conditional subtraction suffices. The resulting quotient has exactly the input width and the output remainder equals the integer remainder. For an in-range appended digit and sufficient capacity, `pop_append` returns the original accumulator bytes and digit.
* [Pack.lean](Pack.lean) proves that a single append gives the message encoding and that three appends from a salt give the ciphertext integer in the specification. Three pops recover the two body digits, then the sender digit, leaving the salt. For arbitrary byte lists, `parse_spec` proves that checking length, salt quotient and sender validity is equivalent to the specification's parser. The theorem `codec_spec` equates the two codec records under the explicit capacity bound.
* [Buffer.lean](Buffer.lean) checks right alignment with zero padding, the correspondence between multiplier bytes and repeated low-byte extraction, and the leading salt check. In `salt_check`, `k` is the number of retained bits in the leading salt byte, including 8 for a byte-aligned salt. The final two theorems apply honest agreement and exact acceptance to the loop model under the action laws, honest sender validation and sufficient capacity.
* [Input.lean](Input.lean) proves that the wrapped borrow bit in `below` compares equal-width byte sequences as unsigned integers. It also checks the byte and bit indices used to reconstruct signed nibble exponents, the range of those exponents and the equality with the tape extracted after salt removal.

## Scope of the model

The specification uses a correct unsigned byte encoding for the radix and input digits. The shift, mask and selection operations are represented by their intended numerical results. For example, `t >> 8` is modeled by division by 256 and the low byte by remainder modulo 256. The proof covers numerical bounds and values at the loop boundaries. Connecting these definitions to all C expressions, array accesses, aliasing rules, compiler behavior and timing requires separate implementation evidence. These are functional results with no confidentiality or side-channel claim.
