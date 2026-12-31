(* Conditioning a uniform masked row on a two-digit validity test. *)
require import AllCore Distr DInterval DList List IntDiv StdOrder StdRing.
require import Chord Tape KeyPool MessagePool MessageLaw TapedPools Joint Factor Radix.
import IntOrder RealOrder Range.

op below_bound (bound z:int) = z < bound.

lemma prefix_mass d m :
  0 < m <= d => mu (digits d) (below_bound m) = m%r/d%r.
proof.
move=> [pos le].
rewrite /digits dinterE (_: d-1+1 = d) 1:/# (_: d-1-0+1 = d) 1:/#.
rewrite (range_cat m) 1:/# // filter_cat eq_in_filter_predT.
+ by move=> i /mem_range hi; rewrite /below_bound; smt().
rewrite eq_in_filter_pred0.
+ by move=> i /mem_range hi; rewrite /below_bound; smt().
by rewrite cats0 size_range; smt().
qed.

lemma prefix_law d m :
  0 < m <= d => dcond (digits d) (below_bound m) = digits m.
proof.
move=> [pos le]; apply eq_distr=> z.
rewrite dcond1E prefix_mass // !digit_point /below_bound.
case: (0 <= z < m) => rg.
+ have -> : z < m by smt().
  have -> : 0 <= z < d by smt().
  by field; smt().
by case: (z < m) => h //=; have -> : !(0 <= z < d) by smt().
qed.

lemma certain_condition (d:'a distr) p :
  is_lossless d => (forall x, x \in d => p x) =>
  mu d p = 1%r /\ dcond d p = d.
proof.
move=> ll yes.
have all := eq1_mu _ _ ll yes.
split=> //; rewrite (@eq_dcond d p predT).
+ by move=> x mem; rewrite /predT (yes x mem).
by apply eq_distr=> x; rewrite dcond1E (is_losslessP _ ll) /predT.
qed.

lemma rows_ll (make:int list -> 'a) n :
  is_lossless (rows make n).
proof.
by apply dmap_ll; apply dlist_ll; apply dinter_ll.
qed.

op codec_ok (b:int) (encode:int*int -> msg) =
  forall p q, p \in (digits b `*` digits b) => q \in (digits b `*` digits b) =>
     encode p = encode q => p = q.

op pair_law (b:int) (encode:int*int -> msg) =
  dmap (digits b `*` digits b) encode.

op reads_bytes (n h b:int) (make:int list -> tapeM) (parse:tapeM -> msg)
               (encode:int*int -> msg) =
  forall xs, xs \in dlist uniform_octet (n+1) =>
   rngM (make xs) /\
   (validM (make xs) <=> low_first n h xs < b*b) /\
   (validM (make xs) => parse (make xs) = encode (separate_digits b (low_first n h xs))).

lemma row_certain n h b make parse encode :
  reads_bytes n h b make parse encode =>
  mu (rows make (n+1)) rngM = 1%r /\
  dcond (rows make (n+1)) rngM = rows make (n+1).
proof.
move=> yes; apply certain_condition; first by apply rows_ll.
by rewrite /rows => u /supp_dmap [xs [mem ->]]; case: (yes xs mem).
qed.

lemma valid_mass n h b make parse encode :
  0 <= n => 0 < h => h %| 256 => 0 < b*b <= h*256^n =>
  reads_bytes n h b make parse encode =>
  mu (rows make (n+1)) validM = (b*b)%r/(h*256^n)%r.
proof.
move=> nn pos div rg yes.
rewrite -(prefix_mass _ _ rg) -(low_first_law n h nn pos div) /rows !dmapE.
apply mu_eq_support => xs mem; rewrite /below_bound /(\o).
by have [_ [ok _]] := yes xs mem; rewrite eq_iff.
qed.

lemma hit_pair n h b make parse encode :
  0 <= n => 0 < h => h %| 256 => 0 < b => 0 < b*b <= h*256^n =>
  reads_bytes n h b make parse encode =>
  messages (rows make (n+1)) parse = pair_law b encode.
proof.
move=> nn pos div pb rg yes.
have [_ stable] := row_certain _ _ _ _ _ _ yes.
rewrite /messages /valid_law stable /rows dcond_dmap dmap_comp.
rewrite /pair_law -(split_uniform b b pb pb) -(prefix_law _ _ rg).
rewrite -(low_first_law n h nn pos div) dcond_dmap !dmap_comp.
have eqv : dcond (dlist uniform_octet (n+1)) (below_bound (b*b) \o low_first n h) =
           dcond (dlist uniform_octet (n+1)) (validM \o make).
+ apply eq_dcond=> xs mem; rewrite /below_bound /(\o).
  by have [_ [ok _]] := yes xs mem; smt().
rewrite eqv; apply eq_dmap_in => xs /dcond_supp [mem pass].
by have [_ [_ agree]] := yes xs mem; apply agree.
qed.

lemma pair_point b encode x :
  0 < b => codec_ok b encode =>
  mu1 (pair_law b encode) x <= 1%r/(b*b)%r.
proof.
move=> pos inj.
case: (x \in pair_law b encode) => in_x; last first.
+ move/supportPn: in_x => ->.
  by apply divr_ge0 => //; rewrite le_fromint; smt().
move: in_x; rewrite /pair_law => /supp_dmap [[u v] [mem ->]].
rewrite dmap1E (@mu_eq_support _ _ (pred1 (u,v))).
+ move=> p h; rewrite /pred1 /(\o); apply eq_iff.
  by split=> [eq|->]; [apply inj|].
rewrite dprod1E !digit_point.
move: mem; rewrite supp_dprod !digit_range => -[-> ->] /=.
by rewrite fromintM.
qed.

lemma byte_retry n h b make parse encode :
  0 <= n => 0 < h => h %| 256 => 0 < b*b <= h*256^n =>
  reads_bytes n h b make parse encode =>
  mu (dlist (rows make (n+1)) 256) (message_result Retry) =
    (1%r - (b*b)%r/(h*256^n)%r)^256.
proof.
move=> nn pos div rg yes.
have [sure stable] := row_certain _ _ _ _ _ _ yes.
rewrite message_retry // 1:/# sure stable (valid_mass _ _ _ _ _ _ nn pos div rg yes).
by rewrite RField.expr1z.
qed.

lemma tight_ratio (m d:int) :
  0 < m <= d => d <= 2*m =>
  (1%r - m%r/d%r)^256 <= (1%r/2%r)^256.
proof.
move=> rg tight.
apply ler_pexp => //.
have den : 0%r < d%r by rewrite lt_fromint; smt().
have low : 1%r/2%r <= m%r/d%r.
+ rewrite ler_pdivl_mulr //.
  have le : d%r <= (2*m)%r by rewrite le_fromint.
  by move: le; rewrite (fromintM 2); smt().
have high : m%r/d%r <= 1%r.
+ by rewrite ler_pdivr_mulr //= le_fromint; smt().
by smt().
qed.

lemma tight_budget n h b make parse encode :
  0 <= n => 0 < h => h %| 256 => 0 < b*b <= h*256^n => h*256^n <= 2*(b*b) =>
  reads_bytes n h b make parse encode =>
  mu (dlist (rows make (n+1)) 256) (message_result Retry) <= (1%r/2%r)^256.
proof.
move=> nn pos div rg tight yes.
rewrite (byte_retry _ _ _ _ _ _ nn pos div rg yes).
by apply tight_ratio.
qed.
