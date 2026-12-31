(* Exact pool multiplier and adaptive explicit-rejection bound. *)
require import AllCore Distr StdOrder Real Chord TwoStage Failure.
require import LazyKey Fair KeyPool MessagePool Joint Combined.
import RealOrder.

lemma pool_answer (A <: Observer {-LazyH}) (k:tapeK distr) (m:tapeM distr)
                  (f:decoder) (flag bit:bool) &r :
  is_lossless k => is_lossless m => 0%r < mu m rngM => 0%r < mass k m =>
  Pr[Staged(A).game(raw_law k m,f,flag,bit) @ &r : res] =
  mass k m * Pr[Lazy(A).game(dlet (filtered k m) f,flag,bit) @ &r : res].
proof.
move=> lk lm q p.
have pos : 0%r < mu (raw_law k m) success by rewrite success_mass_pair.
by rewrite (staged_mass A _ f flag bit &r (raw_ll _ _ lk lm))
       (success_mass_pair k m q) (staged_success A _ f flag bit &r) (induced_eq _ _ _ q pos).
qed.

lemma scale_distance (c p q e:real) :
  0%r <= c => `|p-q| <= e => `|c*p-c*q| <= c*e.
proof.
move=> pos h.
have eq : c*p-c*q = c*(p-q) by ring.
by rewrite eq normrM (ger0_norm _ pos); apply ler_wpmul2l.
qed.

lemma pool_distance (A <: Observer {-LazyH}) (k:tapeK distr) (m:tapeM distr)
                    (f:decoder) (flag:bool) &r :
  is_lossless k => is_lossless m => 0%r < mu m rngM => 0%r < mass k m =>
  is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Staged(A).game(raw_law k m,f,flag,true) @ &r : res])
       (Pr[Staged(A).game(raw_law k m,f,flag,false) @ &r : res]) <=
    mass k m * Pr[Lazy(A).game(dlet (filtered k m) f,flag,false) @ &r : LazyH.hit] / 2%r.
proof.
move=> lk lm q p lkey ll.
rewrite (pool_answer A _ _ f flag true &r lk lm q p)
        (pool_answer A _ _ f flag false &r lk lm q p).
apply bias_distance; apply scale_distance; first by smt().
by apply (lazy_distance A _ flag &r lkey ll).
qed.
