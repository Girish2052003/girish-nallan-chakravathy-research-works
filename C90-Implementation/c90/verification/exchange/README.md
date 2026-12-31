# Bounded exchange composition

The [Lean model](Bounded.lean) combines the T1–T8 functional construction with the 256-candidate selection and explicit failure logic of the bounded control model. Run `sh check.sh` here.

* `sender_image` extracts the first eligible message bytes and the successful encryption condition from a successful `encBody` result. A failed entropy call, a miss and an unsuccessful required encryption each exclude this result.
* `recv_ok` characterizes the fresh ciphertext and key produced by re-encrypting the recovered message. The equality test is the control model's fold of bytewise XORs.
* `accepted_exact` removes the recovery witness using T6. Under the honest parser assumption, acceptance is equivalent to membership in the encryption image with the same derived key and both completion flags true.
* `failed_clears` shows that every unsuccessful return from this receiver model has a zero key.
* `successful_exchange` proves receipt of the encapsulated key whenever the sender succeeds and both required receiver computations complete.

The recipient is fixed after successful local key and nonidentity checks. The action interface, correctness on an honest packet, deterministic hash outputs, message decoder, valid input objects and the interpretation of successful primitive calls are supplied by the model. The proof does not imply the completion flags are always true. It does not derive these input contracts from the semantics of C.
