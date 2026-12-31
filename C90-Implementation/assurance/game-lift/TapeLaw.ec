(* Event equality under arbitrary processing of consecutive callback rows. *)
require import AllCore Distr DList List DInterval StdOrder Tape Cursor.
import IntOrder.

op prefilled (f:int list list -> 'a) w n =
  dmap (dlist uniform_octet (w*n)) (fun xs => f (slices w n xs)).

op fresh (f:int list list -> 'a) w n =
  dmap (dlist (dlist uniform_octet w) n) f.

lemma prefilled_eq (f:int list list -> 'a) w n :
  0 <= w => 0 <= n => prefilled f w n = fresh f w n.
proof.
move=> ww nn; rewrite /fresh /prefilled.
by rewrite -(slicing_law uniform_octet w n ww nn) dmap_comp.
qed.

lemma all_profiles (keygen:int list list -> 'a) (encaps:int list list -> 'b) :
  prefilled keygen 38 2 = fresh keygen 38 2 /\
  prefilled keygen 52 2 = fresh keygen 52 2 /\
  prefilled keygen 66 2 = fresh keygen 66 2 /\
  prefilled encaps 130 256 = fresh encaps 130 256 /\
  prefilled encaps 194 256 = fresh encaps 194 256 /\
  prefilled encaps 258 256 = fresh encaps 258 256.
proof. by rewrite !prefilled_eq. qed.

lemma table_32_64 maxsize :
  4294967295 <= maxsize =>
  required_length true maxsize 38 2 = 76 /\
  required_length true maxsize 52 2 = 104 /\
  required_length true maxsize 66 2 = 132 /\
  required_length true maxsize 130 256 = 33280 /\
  required_length true maxsize 194 256 = 49664 /\
  required_length true maxsize 258 256 = 66048.
proof. by move=> mx; rewrite /required_length !IntDiv.lez_divRL //; smt(). qed.

lemma width_16 :
  required_length true 65535 130 256 = 33280 /\
  required_length true 65535 194 256 = 49664 /\
  required_length true 65535 258 256 = 0.
proof. by rewrite /required_length !IntDiv.lez_divRL //. qed.

op wrapper_ok dst data supported maxsize width count length core_ok left =
  gate dst data supported maxsize width count length /\ core_ok /\ left = 0.

lemma wrapper_guard dst data supported maxsize w n length core_ok remaining :
  0 < w => 0 < n =>
  (wrapper_ok dst data supported maxsize w n length core_ok remaining <=>
    dst /\ data /\ supported /\ length = w*n /\ length <= maxsize /\ core_ok /\ remaining = 0).
proof. by move=> ww nn; rewrite /wrapper_ok guard_exact //; smt(). qed.
