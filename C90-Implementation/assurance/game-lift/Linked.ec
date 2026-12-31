(* Use the source sampler controls inside the observer experiment. *)
require import AllCore Distr StdOrder Real List Chord TwoStage Failure LazyKey.
require import KeyPool MessagePool Joint Combined Prefix Advantage Factor PooledSource.
import RealOrder.

module Linked (A:Observer) = {
  proc game(k:tapeK distr,m:tapeM distr,make:decoder,cca b:bool) : bool = {
    var rows,z;
    rows <@ Sampled.game(k,m);
    z <- false;
    if (rows <> None) {
      z <@ Lazy(A).game(make (oget rows),cca,b);
    }
    return z;
  }
}.

lemma linked_equiv (A <: Observer {-LazyH}) :
  equiv [Linked(A).game ~ Staged(A).game :
    d{2} = raw_law k{1} m{1} /\ ={make,cca,b,glob A,glob LazyH} ==> ={res}].
proof.
proc; inline Sampled.game.
seq 5 1 : (rows{1} = (if success u{2} then Some (chosen u{2}) else None) /\
           ={make,cca,b,glob A,glob LazyH}).
+ seq 3 1 : (={u,make,cca,b,glob A,glob LazyH} /\ size u{1}.`2 = 256).
  - by auto => />; smt(input_size).
  exlim u{1} => x; wp.
  call{1} (_: u = x /\ size x.`2 = 256 ==> res = (if success x then Some (chosen x) else None)).
  - by conseq select_total (selected_contract x).
  by auto => /> /#.
sp; if; [by auto => /> /# | | by auto].
call (_: ={d,cca,b,glob A,glob LazyH} ==> ={res}); first by sim.
by auto => /> /#.
qed.

lemma as_staged (A <: Observer {-LazyH}) k m f flag bit &r :
  Pr[Linked(A).game(k,m,f,flag,bit) @ &r : res] =
  Pr[Staged(A).game(raw_law k m,f,flag,bit) @ &r : res].
proof. by byequiv (linked_equiv A). qed.

lemma linked_two_stage (A <: Phases {-Audit,-Slots,-LazyH}) (k:tapeK distr)
                       (m:tapeM distr) build parse (flag:bool) (a:real) &r :
  0 <= quota => 0%r <= a => (forall x, mu1 (messages m parse) x <= a) =>
  is_lossless k => is_lossless m => 0%r < mu m rngM => 0%r < mass k m =>
  is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  bias (Pr[Linked(Stages(A)).game(k,m,separate build parse,flag,true) @ &r : res])
       (Pr[Linked(Stages(A)).game(k,m,separate build parse,flag,false) @ &r : res]) <=
    mass k m *
    (Pr[Lazy(Stages(A)).game(worlds k build `*` messages m parse,flag,false)
          @ &r : LazyH.direct] + quota%r * a) / 2%r.
proof.
move=> cap nn atom lk lm pos ok lkey l1 l2.
rewrite !(as_staged (Stages(A)) k m (separate build parse) flag _ &r).
by apply (pooled_two_stage A _ _ build parse flag a &r cap nn atom lk lm pos ok lkey l1 l2).
qed.
