(* Feeding the two key rows and all 256 message rows to abstract decoders. *)
require import AllCore Distr DList List DInterval StdOrder.
require import KeyPool MessagePool Joint Tape TapeLaw.
import IntOrder.

op rows (f:int list -> 'a) (w:int) = dmap (dlist uniform_octet w) f.
op first_two (xs:'a list) = (head witness xs,head witness (behead xs)).

lemma two_rows (d:'a distr) :
  dmap (dlist d 2) first_two = d `*` d.
proof.
rewrite (_: 2 = 1+1) // dlistS //= dlist1 /=.
rewrite !(dmap_dprodE d _) dmap_dlet dprod_dlet.
apply eq_dlet => // x /=.
rewrite dmap_comp dmap_comp.
by apply eq_dmap.
qed.

lemma prefilled_rows (f:int list -> 'a) w n :
  0 <= w => 0 <= n =>
  prefilled (map f) w n = dlist (rows f w) n.
proof. by move=> ww nn; rewrite prefilled_eq // /fresh /rows dlist_dmap. qed.

lemma exact_raw (f:int list -> tapeK) (g:int list -> tapeM) w v :
  0 < w => 0 < v =>
  dmap (prefilled (map f) w 2) first_two `*` prefilled (map g) v 256 =
  raw_law (rows f w) (rows g v).
proof. by move=> ww vv; rewrite !prefilled_rows // 1,2:/# two_rows. qed.

lemma prefilled_conditional (f:int list -> tapeK) (g:int list -> tapeM) w v :
  0 < w => 0 < v => 0%r < mu (rows g v) rngM =>
  0%r < mu (raw_law (rows f w) (rows g v)) success =>
  dmap (dcond (dmap (prefilled (map f) w 2) first_two `*`
                 prefilled (map g) v 256) success) chosen =
     filtered (rows f w) (rows g v).
proof.
move=> ww vv q p; rewrite (exact_raw _ _ _ _ ww vv).
by apply conditional_inputs.
qed.
