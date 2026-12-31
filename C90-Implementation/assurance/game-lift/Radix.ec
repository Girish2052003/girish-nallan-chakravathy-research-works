(* Integer observations of independent octets, with a reduced high digit. *)
require import AllCore Distr DInterval DList List IntDiv StdOrder StdRing Tape.
import IntOrder MUnit.

op digits (bound:int) = dinter 0 (bound-1).
op combine (d:int) (p:int*int) = p.`1*d+p.`2.
op separate_digits (d:int) (z:int) = (z %/ d, z %% d).

lemma digit_range d z : z \in digits d <=> 0 <= z < d.
proof. by rewrite /digits supp_dinter; smt(). qed.

lemma digit_point d z :
  mu1 (digits d) z = if 0 <= z < d then 1%r/d%r else 0%r.
proof.
rewrite /digits dinter1E (_: d-1-0+1 = d) 1:/#.
by have -> : (0 <= z <= d-1) = (0 <= z < d) by smt().
qed.

lemma reconstruct d z : combine d (separate_digits d z) = z.
proof. by rewrite /combine /separate_digits /= -(divz_eq z d). qed.

lemma split_pair d (p:int*int) :
  0 < d => 0 <= p.`2 < d => separate_digits d (combine d p) = p.
proof.
case: p => [x y] /= pos rg; rewrite /separate_digits /combine /=.
have h := euclideUl d x y (x*d+y) _ _.
+ by rewrite -(divz_eq (x*d+y) d).
+ by rewrite gtr0_norm.
by case: h => <- <-.
qed.

lemma quotient_range d bound z :
  0 < d => (0 <= z %/ d < bound) = (0 <= z < bound*d).
proof. by move=> pos; rewrite divz_ge0 // ltz_divLR. qed.

lemma combine_uniform d bound :
  0 < d => 0 < bound =>
  dmap (digits bound `*` digits d) (combine d) = digits (bound*d).
proof.
move=> pd pb; apply eq_distr=> z.
rewrite (dmap1E_can _ _ (separate_digits d)).
+ by apply reconstruct.
+ by move=> p; rewrite supp_dprod !digit_range => -[_ h]; apply split_pair.
rewrite /separate_digits dprod1E !digit_point quotient_range //.
have -> : 0 <= z %% d < d by rewrite modz_ge0 1:/# ltz_pmod.
case: (0 <= z < bound*d) => //=.
by move=> _; rewrite fromintM.
qed.

lemma split_uniform d bound :
  0 < d => 0 < bound =>
  dmap (digits (bound*d)) (separate_digits d) = digits bound `*` digits d.
proof.
move=> pd pb; rewrite -(combine_uniform d bound pd pb) dmap_comp.
apply dmap_id_eq_in => p; rewrite supp_dprod !digit_range => -[_ h].
by apply split_pair.
qed.

op value (s:int list) = foldl (fun x i => x*256 + i) 0 s.

lemma value_append xs y : value (rcons xs y) = value xs * 256 + y.
proof. by rewrite /value foldl_rcons. qed.

lemma value_law n :
  0 <= n => dmap (dlist uniform_octet n) value = digits (256^n).
proof.
elim: n => [|n nn ih].
+ rewrite dlist0 // dmap_dunit expr0.
  apply eq_distr=> x; rewrite dunit1E digit_point /value /=.
  by case: (0 = x) => hx; smt().
rewrite dlistSr // dmap_comp exprSr // -(combine_uniform 256 (256^n)) //.
+ by rewrite expr_gt0.
rewrite -ih dmap_dprodL dmap_comp.
by apply eq_dmap => -[a b]; rewrite /(\o) /combine /= value_append.
qed.

op low_first (n headsize:int) (xs:int list) =
  (head witness xs %% headsize) * 256^n + value (behead xs).

lemma head_law h :
  0 < h => h %| 256 =>
  dmap uniform_octet (fun x => x %% h) = digits h.
proof. by move=> pos div; apply (duni_range_dvd 256 h). qed.

lemma low_first_law n h :
  0 <= n => 0 < h => h %| 256 =>
  dmap (dlist uniform_octet (n+1)) (low_first n h) = digits (h*256^n).
proof.
move=> nn pos div.
rewrite dlistS // dmap_comp -(combine_uniform (256^n) h) //.
+ by rewrite expr_gt0.
rewrite -(value_law n nn) -(head_law h pos div) dmap_dprod dmap_comp.
by apply eq_dmap => -[a b]; rewrite /(\o) /low_first /combine.
qed.
