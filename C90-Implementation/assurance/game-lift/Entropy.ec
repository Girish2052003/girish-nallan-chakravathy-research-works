(* Instantiate the two-stage bound with decoded independent octets. *)
require import AllCore Distr DInterval DList List IntDiv StdOrder StdRing Real.
require import Chord TwoStage Failure LazyKey Prefix Factor Joint KeyPool MessagePool.
require import Tape TapeLaw TapedPools Linked PooledSource Radix DigitLaw.
import RealOrder.

op prefilled_bytes (f:int list -> tapeK) (g:int list -> tapeM) (w n:int) =
  dmap (prefilled (map f) w 2) first_two `*` prefilled (map g) (n+1) 256.

lemma readback_result f g w n test &r :
  0 < w => 0 <= n =>
  0%r < mu (rows g (n+1)) rngM => 0%r < mu (prefilled_bytes f g w n) success =>
  Pr[Sampled.game(rows f w,rows g (n+1)) @ &r : res <> None /\ test (oget res)] =
     mu (prefilled_bytes f g w n) (predI success (test \o chosen)).
proof.
move=> ww nn; rewrite /prefilled_bytes exact_raw // 1:/# => q pos.
have ok : 0%r < mass (rows f w) (rows g (n+1)) by rewrite -(success_mass_pair _ _ q).
rewrite source_selected // -(success_mass_pair _ _ q) -(conditional_inputs _ _ q pos).
by rewrite dmapE dcondE; field; smt().
qed.

lemma byte_two_stage (A <: Phases {-Audit,-Slots,-LazyH}) f g w n h b build parse encode
                     (flag:bool) &r :
  0 < w => 0 <= n => 0 < h => h %| 256 => 0 < b => 0 < b*b <= h*256^n =>
  reads_bytes n h b g parse encode => codec_ok b encode =>
  0 <= quota => is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  bias (Pr[Linked(Stages(A)).game(rows f w,rows g (n+1),separate build parse,flag,true) @ &r : res])
       (Pr[Linked(Stages(A)).game(rows f w,rows g (n+1),separate build parse,flag,false) @ &r : res]) <=
    mu (prefilled_bytes f g w n) success *
    (Pr[Lazy(Stages(A)).game(worlds (rows f w) build `*` pair_law b encode,flag,false)
          @ &r : LazyH.direct] + quota%r * (1%r/(b*b)%r)) / 2%r.
proof.
move=> ww nn pos div pb rg yes inj cap lkey l1 l2.
rewrite /prefilled_bytes exact_raw // 1:/#.
case: (mu (raw_law (rows f w) (rows g (n+1))) success = 0%r) => empty.
+ have ll := raw_ll _ _ (rows_ll f w) (rows_ll g (n+1)).
  rewrite empty !(as_staged (Stages(A)) (rows f w) (rows g (n+1)) (separate build parse) flag _ &r).
  rewrite !(zero_pools (Stages(A)) _ (separate build parse) flag _ &r ll empty).
  by rewrite /bias /=; smt().
have [sure _] := row_certain _ _ _ _ _ _ yes.
have p : 0%r < mu (rows g (n+1)) rngM by rewrite sure.
have ok : 0%r < mass (rows f w) (rows g (n+1)).
+ by rewrite -(success_mass_pair _ _ p); smt(ge0_mu).
have unif := hit_pair _ _ _ _ _ _ nn pos div pb rg yes.
have atom : forall x, mu1 (messages (rows g (n+1)) parse) x <= 1%r/(b*b)%r.
+ by move=> x; rewrite unif; apply pair_point.
have nonneg := ler_trans _ _ _ (ge0_mu1 _ witness) (atom witness).
rewrite (success_mass_pair _ _ p) -unif.
by apply (linked_two_stage A _ _ build parse flag _ &r cap nonneg atom
          (rows_ll _ _) (rows_ll _ _) p ok lkey l1 l2).
qed.
