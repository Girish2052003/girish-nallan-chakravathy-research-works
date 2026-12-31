(* Instantiate the library's fair-bit experiment with both Lazy games. *)
require import AllCore Distr StdOrder Real Chord TwoStage Failure LazyKey.
require LorR.
import RealOrder.

type params = (world * msg) distr * bool.
clone LorR as Toss with type input <- params.

module RealKey (A:Observer) = {
  proc main(p:params) : bool = {
    var z;
    z <@ Lazy(A).game(p.`1,p.`2,true);
    return z;
  }
}.

module FreshKey (A:Observer) = {
  proc main(p:params) : bool = {
    var z;
    z <@ Lazy(A).game(p.`1,p.`2,false);
    return z;
  }
}.

module Guess (A:Observer) = Toss.RandomLR(RealKey(A), FreshKey(A)).

lemma real_branch (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  Pr[RealKey(A).main((ds,flag)) @ &m : res] =
  Pr[Lazy(A).game(ds,flag,true) @ &m : res].
proof. byequiv (_: p{1} = (d{2},cca{2}) /\ b{2} /\ ={glob A,glob LazyH} ==> ={res}) => //; proc *; inline{1} RealKey(A).main; wp.
call (_: ={d,cca,b,glob A,glob LazyH} ==> ={res}); first by sim.
by auto => /> /#. qed.

lemma fresh_branch (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  Pr[FreshKey(A).main((ds,flag)) @ &m : res] =
  Pr[Lazy(A).game(ds,flag,false) @ &m : res].
proof. byequiv (_: p{1} = (d{2},cca{2}) /\ !b{2} /\ ={glob A,glob LazyH} ==> ={res}) => //; proc *; inline{1} FreshKey(A).main; wp.
call (_: ={d,cca,b,glob A,glob LazyH} ==> ={res}); first by sim.
by auto => /> /#. qed.

lemma fresh_lossless (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless ds => is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  Pr[FreshKey(A).main((ds,flag)) @ &m : true] = 1%r.
proof.
move=> ls lk ll.
have la : islossless A(LazyH).run by apply (ll LazyH); islossless.
byphoare (_: p = (ds,flag) ==> true) => //.
proc; inline Lazy(A).game.
seq 4 : true 1%r 1%r _ 0%r true => //.
+ by auto.
+ by islossless.
qed.

lemma fair_distance (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless ds => is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Guess(A).main((ds,flag)) @ &m : res] - 1%r/2%r| <=
    Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.hit] / 2%r.
proof.
move=> ls lk ll.
have l := fresh_lossless A ds flag &m ls lk ll.
have e := Toss.pr_AdvLR_AdvRndLR (RealKey(A)) (FreshKey(A)) &m (ds,flag) l.
rewrite (real_branch A ds flag &m) (fresh_branch A ds flag &m) in e.
have h := lazy_distance A ds flag &m lk ll.
smt().
qed.
