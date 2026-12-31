(* Single challenge revealed on demand. G, H and (in CCA mode)
   decapsulation are accessible on either side of the challenge. *)
require import AllCore Distr StdOrder Real Chord.
import RealOrder.

op open_answer (s : world) (x : msg) (h : msg -> key) (kx : key) (c : ct) =
  if checked s c = None then None else
  let m = oget (checked s c) in Some (if m = x then kx else h m).

lemma before_off s x h k1 k2 c :
  c <> code s x => open_answer s x h k1 c = open_answer s x h k2 c.
proof.
move=> ne.
have p : forall (k : key), open_answer s x h k c = answer s x h k c.
+ by rewrite /open_answer /answer; smt().
by rewrite !p (off_point s x h k1 k2 c).
qed.

op reply (cca post : bool) (s : world) (x : msg) (h : msg -> key) (kx : key) (c : ct) =
  if !cca then None else if post then answer s x h kx c else open_answer s x h kx c.

op prior (cca post : bool) (s : world) (x : msg) (c : ct) =
  cca /\ !post /\ c = code s x.

lemma reply_except cca post s x h k1 k2 c :
  !prior cca post s x c => reply cca post s x h k1 c = reply cca post s x h k2 c.
proof.
rewrite /prior /reply.
by case: cca => //=; case: post => //=; smt(off_point before_off).
qed.

lemma cpa_closed post s x h k c :
  reply false post s x h k c = None /\ !prior false post s x c.
proof. by rewrite /reply /prior. qed.

lemma post_exclusion cca s x h k :
  reply cca true s x h k (code s x) = None /\ !prior cca true s x (code s x).
proof. by rewrite /reply /prior /answer; case: cca. qed.

module type Online = {
  proc g(m:msg) : coins
  proc d(c:ct) : key option
  proc h(m:msg) : key
  proc challenge() : ct * key
}.
module type Observer (O:Online) = {
  proc run(pk:pkey) : bool
}.

module Session = {
  var cca, post : bool
  var s : world
  var x : msg
  var other : msg -> key
  var special, shown : key
  var hit, direct, early : bool

  proc g(m:msg) : coins = { return tape s m; }
  proc d(c:ct) : key option = {
    early <- early \/ prior cca post s x c;
    hit <- hit \/ prior cca post s x c;
    return reply cca post s x other special c;
  }
  proc h(m:msg) : key = {
    direct <- direct \/ m = x;
    hit <- hit \/ m = x;
    return if m = x then special else other m;
  }
  proc challenge() : ct * key = {
    post <- true;
    return (code s x, shown);
  }
}.

module Experiment (A:Observer) = {
  proc game(cca b:bool) : bool = {
    var fresh,z;
    Session.s <$ di;
    Session.x <$ dm;
    Session.other <$ dh;
    Session.shown <$ dk;
    fresh <$ dk;
    Session.special <- if b then Session.shown else fresh;
    Session.cca <- cca;
    Session.post <- false;
    Session.hit <- false;
    Session.direct <- false;
    Session.early <- false;
    z <@ A(Session).run(public Session.s);
    return z;
  }
}.

lemma online_coupling (A <: Observer {-Session}) :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  equiv [Experiment(A).game ~ Experiment(A).game :
    ={cca, glob A} ==> (!Session.hit{2} => ={res})].
proof.
move=> lossA.
proc.
call (: Session.hit, ={Session.s,Session.x,Session.other,Session.cca,Session.post,Session.shown}).
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
+ by proc; auto => />; smt(reply_except).
+ by move=> *; islossless.
+ by move=> *; proc; auto => /> /#.
+ by proc; auto => /> /#.
+ by move=> *; islossless.
+ by move=> *; proc; auto => /> /#.
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
by auto => /> /#.
qed.

lemma classify (A <: Observer {-Session}) (flag:bool) :
  hoare [Experiment(A).game : cca = flag ==>
     Session.hit = (Session.direct \/ Session.early) /\ (Session.early => flag)].
proof.
proc.
call (: Session.cca = flag /\ Session.hit = (Session.direct \/ Session.early) /\
        (Session.early => flag)).
+ by proc; auto.
+ by proc; auto => />; rewrite /prior; smt().
+ by proc; auto => />; smt().
+ by proc; auto.
by auto => />; smt().
qed.

lemma online_distance (A <: Observer {-Session}) (flag:bool) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Experiment(A).game(flag,true) @ &m : res] - Pr[Experiment(A).game(flag,false) @ &m : res]|
    <= Pr[Experiment(A).game(flag,false) @ &m : Session.hit].
proof.
move=> lossA.
have up : Pr[Experiment(A).game(flag,true) @ &m : res] <=
          Pr[Experiment(A).game(flag,false) @ &m : res \/ Session.hit].
+ by byequiv (online_coupling A lossA) => // /#.
have lo : Pr[Experiment(A).game(flag,false) @ &m : res /\ !Session.hit] <=
          Pr[Experiment(A).game(flag,true) @ &m : res].
+ byequiv (: ={cca,glob A} ==> (!Session.hit{1} => ={res}))=> // [|/#].
  by symmetry; conseq (online_coupling A lossA) => /#.
have partition : Pr[Experiment(A).game(flag,false) @ &m : res] <=
        Pr[Experiment(A).game(flag,false) @ &m : res /\ !Session.hit] +
        Pr[Experiment(A).game(flag,false) @ &m : Session.hit].
+ rewrite Pr [mu_split Session.hit]; smt(mu_sub).
move: up; rewrite Pr [mu_or] ler_norml; smt(ge0_mu).
qed.

lemma hit_split (A <: Observer {-Session}) (flag:bool) &m :
    Pr[Experiment(A).game(flag,false) @ &m : Session.hit] <=
    Pr[Experiment(A).game(flag,false) @ &m : Session.direct] +
    Pr[Experiment(A).game(flag,false) @ &m : Session.early].
proof.
have hh : Pr[Experiment(A).game(flag,false) @ &m : Session.hit] <=
          Pr[Experiment(A).game(flag,false) @ &m : Session.direct \/ Session.early].
+ have z : Pr[Experiment(A).game(flag,false) @ &m :
       Session.hit /\ !(Session.direct \/ Session.early)] = 0%r.
  + byphoare (_: cca = flag ==> Session.hit /\ !(Session.direct \/ Session.early)) => //.
    hoare; conseq (classify A flag) => /#.
  rewrite Pr [mu_split (Session.direct \/ Session.early)] z; smt(mu_sub).
move: hh; rewrite Pr [mu_or]; smt(ge0_mu).
qed.

lemma early_cpa (A <: Observer {-Session}) &m :
    Pr[Experiment(A).game(false,false) @ &m : Session.early] = 0%r.
proof.
byphoare (_: !cca ==> Session.early) => //.
hoare; conseq (classify A false) => /#.
qed.

lemma online_bias (A <: Observer {-Session}) (flag:bool) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Experiment(A).game(flag,true) @ &m : res])
       (Pr[Experiment(A).game(flag,false) @ &m : res]) <=
    (Pr[Experiment(A).game(flag,false) @ &m : Session.direct] +
     Pr[Experiment(A).game(flag,false) @ &m : Session.early]) / 2%r.
proof.
move=> ll; apply bias_distance.
have h1 := online_distance A flag &m ll.
have h2 := hit_split A flag &m.
smt().
qed.

lemma online_cpa (A <: Observer {-Session}) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Experiment(A).game(false,true) @ &m : res])
       (Pr[Experiment(A).game(false,false) @ &m : res]) <=
    Pr[Experiment(A).game(false,false) @ &m : Session.direct] / 2%r.
proof.
move=> ll; have := online_bias A false &m ll.
rewrite (early_cpa A &m); smt().
qed.

lemma online_bounded (A <: Observer {-Session}) (flag:bool) &m dr df :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  aligned dr => aligned df =>
  ideal dr = Pr[Experiment(A).game(flag,true) @ &m : res] =>
  ideal df = Pr[Experiment(A).game(flag,false) @ &m : res] =>
  bias (bounded dr) (bounded df) <=
    (Pr[Experiment(A).game(flag,false) @ &m : Session.direct] +
     Pr[Experiment(A).game(flag,false) @ &m : Session.early] +
     exceptional dr + exceptional df) / 2%r.
proof.
move=> ll gr gf er ef.
have h := online_bias A flag &m ll.
rewrite -er -ef in h.
have := bounded_transfer dr df _ gr gf h.
smt().
qed.
