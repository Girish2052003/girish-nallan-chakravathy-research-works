(* Product-preserving construction of recipient state and parsed message. *)
require import AllCore Distr StdOrder Real List Chord TwoStage Failure.
require import LazyKey Fair KeyPool MessagePool MessageLaw Joint Combined Bound.
require import Prefix Early Advantage.
import RealOrder.

op separate (build:tapeK -> world distr) (parse:tapeM -> msg) : decoder =
  fun p => dmap (build p.`1) (fun w => (w, parse p.`2)).

op worlds (k:tapeK distr) (build:tapeK -> world distr) =
  dlet (dcond k eligible) build.

op messages (m:tapeM distr) (parse:tapeM -> msg) =
  dmap (valid_law m) parse.

lemma separate_law k m build parse :
  dlet (filtered k m) (separate build parse) =
    worlds k build `*` messages m parse.
proof.
rewrite /filtered /worlds /messages !dprod_dlet !dlet_dlet.
apply eq_dlet => // x /=.
rewrite dlet_dlet.
have left_side : (fun y => dlet (MUnit.dunit (x,y)) (separate build parse)) =
   (fun y => dlet (build x) (fun w => MUnit.dunit (w,parse y))).
+ by apply fun_ext => y /=; rewrite dlet_unit.
have right_side : (fun (w:world) => dlet (dmap (valid_law m) parse) (fun b => MUnit.dunit (w,b))) =
   (fun (w:world) => dlet (valid_law m) (fun y => MUnit.dunit (w,parse y))).
+ by apply fun_ext => w /=; rewrite dlet_dmap.
rewrite left_side right_side.
by apply (dlet_swap (valid_law m) (build x) (fun y w => MUnit.dunit (w,parse y))).
qed.

lemma pooled_two_stage (A <: Phases {-Audit,-Slots,-LazyH}) (k:tapeK distr)
                       (m:tapeM distr) build parse (flag:bool) (a:real) &r :
  0 <= quota => 0%r <= a => (forall x, mu1 (messages m parse) x <= a) =>
  is_lossless k => is_lossless m => 0%r < mu m rngM => 0%r < mass k m =>
  is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  bias (Pr[Staged(Stages(A)).game(raw_law k m,separate build parse,flag,true) @ &r : res])
       (Pr[Staged(Stages(A)).game(raw_law k m,separate build parse,flag,false) @ &r : res]) <=
    mass k m *
    (Pr[Lazy(Stages(A)).game(worlds k build `*` messages m parse,flag,false)
          @ &r : LazyH.direct] + quota%r * a) / 2%r.
proof.
move=> cap nn atom lk lm pos ok lkey l1 l2.
have ll := phases_ll A l1 l2.
have d := pool_distance (Stages(A)) k m (separate build parse) flag &r lk lm pos ok lkey ll.
rewrite separate_law in d.
have e := early_bound A (worlds k build) (messages m parse) flag a &r cap nn atom lkey l1 l2.
have h := union_bound (Stages(A)) (worlds k build `*` messages m parse) flag &r.
move: d => /ler_trans; apply.
apply ler_wpmul2r; first by smt().
by apply ler_wpmul2l; smt().
qed.

lemma message_atom m parse x :
  0%r < mu m rngM => 0%r < mu m (predI rngM validM) =>
  mu1 (messages m parse) x =
    mu m (predI (predI rngM validM) (fun u => parse u = x)) /
    mu m (predI rngM validM).
proof.
move=> p q.
rewrite /messages /valid_law dmap1E !dcondE.
have eq : predI rngM (predI validM (pred1 x \o parse)) =
   predI (predI rngM validM) (fun u => parse u = x).
+ by apply fun_ext => y; rewrite /predI /pred1 /(\o); smt().
by rewrite eq; field; smt().
qed.

lemma zero_pools (A <: Observer {-LazyH}) (ds:raw distr) f flag bit &m :
  is_lossless ds => mu ds success = 0%r =>
  Pr[Staged(A).game(ds,f,flag,bit) @ &m : res] = 0%r.
proof.
move=> ll none; by rewrite (staged_mass A _ f flag bit &m ll) none.
qed.
