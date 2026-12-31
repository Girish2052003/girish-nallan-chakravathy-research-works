(* Equal-width slicing of a caller-supplied random tape. *)
require import AllCore Distr DList List DInterval StdOrder.
import IntOrder.

op slices (width count:int) (xs:'a list) =
  mkseq (fun i => take width (drop (width*i) xs)) count.

lemma slice_add (width i:int) (xs:'a list) :
  0 <= i =>
  slices width (i+1) xs =
    rcons (slices width i xs) (take width (drop (width*i) xs)).
proof. by move=> nn; rewrite /slices mkseqS. qed.

lemma first_block (width count:int) (x:'a list) xs :
  0 <= width => 0 <= count => size x = width =>
  slices width (count+1) (x ++ xs) = x :: slices width count xs.
proof.
move=> w n len.
rewrite /slices mkseqSr //= drop0 take_size_cat //.
split; first by trivial.  apply (eq_from_nth witness); first by rewrite !size_mkseq.
rewrite size_mkseq lez_maxr // => i hi.
rewrite !nth_mkseq //=.
have step : width * (1+i) = width + width * i by ring.
have nn : 0 <= width * i by apply mulr_ge0; smt().
by rewrite step drop_catr 1:/# len; congr; congr; ring.
qed.

lemma invert_slices (width:int) (rows:'a list list) :
  0 <= width => all (fun row => size row = width) rows =>
  slices width (size rows) (flatten rows) = rows.
proof.
move=> w; elim: rows => [|x xs ih] /=.
+ by rewrite /slices mkseq0.
move=> [len good].
by rewrite addzC flatten_cons (first_block width (size xs) x (flatten xs) w (size_ge0 xs) len) (ih good).
qed.

lemma slicing_law (d:'a distr) (width count:int) :
  0 <= width => 0 <= count =>
  dmap (dlist d (width*count)) (slices width count) =
    dlist (dlist d width) count.
proof.
move=> w n; rewrite -(dlist_dlist _ _ _ w n) dmap_comp.
apply dmap_id_eq_in => rows.
rewrite supp_dlist // => -[len /allP good].
rewrite /(\o) -len; apply invert_slices => //.
apply allP => row mem.
by apply (supp_dlist_size _ _ _ w (good row mem)).
qed.

op uniform_octet = dinter 0 255.

lemma byte_mass i :
  mu1 uniform_octet i = if 0 <= i <= 255 then 1%r / 256%r else 0%r.
proof. by rewrite /uniform_octet dinter1E. qed.

lemma tape_keygen width :
  0 < width =>
  dmap (dlist uniform_octet (width*2)) (slices width 2) =
  dlist (dlist uniform_octet width) 2.
proof. by move=> w; apply slicing_law; smt(). qed.

lemma tape_encaps width :
  0 < width =>
  dmap (dlist uniform_octet (width*256)) (slices width 256) =
  dlist (dlist uniform_octet width) 256.
proof. by move=> w; apply slicing_law; smt(). qed.
