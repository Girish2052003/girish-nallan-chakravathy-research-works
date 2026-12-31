(* Logical offset and byte-count agreement for the prefilled buffer. *)
require import AllCore StdOrder List IntDiv Tape Cursor TapeLaw Source.
import IntOrder.

lemma profile_table :
  src_profile 128 = Some (38,130) /\
  src_profile 192 = Some (52,194) /\
  src_profile 256 = Some (66,258) /\
  (forall p, p <> 128 => p <> 192 => p <> 256 => src_profile p = None).
proof. by rewrite /src_profile; smt(). qed.

lemma bytes_K result maxsize width :
  src_keygen_bytes result maxsize width = required_length (result = 0) maxsize width 2.
proof. by rewrite /src_keygen_bytes /required_length; smt(). qed.

lemma bytes_M result maxsize width :
  src_encaps_bytes result maxsize width = required_length (result = 0) maxsize width 256.
proof. by rewrite /src_encaps_bytes /required_length; smt(). qed.

lemma read_cursor (xs:int list) (request width0 offset:int) :
  hoare [Cursor.read :
    Cursor.rest = xs /\ Cursor.left = size xs /\ Cursor.width = width0 /\
    n = request /\ 0 <= request ==>
    src_read request width0 (size xs) offset =
      (b2i (res <> None), if res = None then offset else offset + size (oget res), Cursor.left) /\
    (res = None => Cursor.rest = xs) /\
    (res <> None => oget res ++ Cursor.rest = xs)].
proof.
proc; auto => />; rewrite /src_read /b2i; smt(size_take cat_take_drop).
qed.

lemma gate_K dst data result maxsize width length ok remaining :
  0 < width =>
  let t = src_keygen_gate dst data length (src_keygen_bytes result maxsize width)
             (b2i ok) remaining in
  t.`1 = gate dst data (result = 0) maxsize width 2 length /\
  (t.`1 => t.`2 = width) /\
  (t.`3 = 1 <=> wrapper_ok dst data (result = 0) maxsize width 2 length ok remaining).
proof.
move=> ww.
have h := gate_division dst data (result = 0) maxsize width 2 length _ ww; first by trivial.
rewrite bytes_K /src_keygen_gate /wrapper_ok /gate /b2i.
move: h; rewrite /gate; smt().
qed.

lemma gate_M dst data result maxsize width length ok remaining :
  0 < width =>
  let t = src_encaps_gate dst data length (src_encaps_bytes result maxsize width)
             (b2i ok) remaining in
  t.`1 = gate dst data (result = 0) maxsize width 256 length /\
  (t.`1 => t.`2 = width) /\
  (t.`3 = 1 <=> wrapper_ok dst data (result = 0) maxsize width 256 length ok remaining).
proof.
move=> ww.
have h := gate_division dst data (result = 0) maxsize width 256 length _ ww; first by trivial.
rewrite bytes_M /src_encaps_gate /wrapper_ok /gate /b2i.
move: h; rewrite /gate; smt().
qed.
