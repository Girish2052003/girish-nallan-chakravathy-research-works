(* A single attempt with a private setup gate and a Boolean receiver.
   The joint law includes an arbitrary choice of latent tapes. *)
require import AllCore Distr StdOrder Real Chord TwoStage.
import RealOrder.

op ready : world -> msg -> bool.
op receive_ok : world -> ct -> bool.
op accepted (s:world) (c:ct) =
  if receive_ok s c then checked s c else None.

lemma received_iff s c m :
  accepted s c = Some m <=>
  receive_ok s c /\ recover s c = Some m /\ code s m = c.
proof. rewrite /accepted /checked; case: (recover s c) => [|v] /=; smt(). qed.

lemma response_match s c x :
  accepted s c = Some x => c = code s x.
proof. by rewrite received_iff; smt(). qed.

op earlier (cca post:bool) (s:world) (x:msg) (c:ct) =
  cca /\ !post /\ accepted s c = Some x.

op deliver (cca post:bool) (s:world) (x:msg) (h:msg -> key) (kx:key) (c:ct) =
  if !cca \/ (post /\ c = code s x) \/ accepted s c = None then None else
  let m = oget (accepted s c) in Some (if m = x then kx else h m).

lemma earlier_prior cca post s x c :
  earlier cca post s x c => prior cca post s x c.
proof. rewrite /earlier /prior; smt(response_match). qed.

lemma deliver_reject cca post s x h k c :
  (!cca \/ (post /\ c = code s x) \/ !receive_ok s c) =>
  deliver cca post s x h k c = None.
proof. by rewrite /deliver /accepted; smt(). qed.

lemma deliver_except cca post s x h k1 k2 c :
  !earlier cca post s x c =>
  deliver cca post s x h k1 c = deliver cca post s x h k2 c.
proof.
move: (response_match s c x).
rewrite /deliver /earlier.
case: (accepted s c) => [|m] /=; smt().
qed.

module Gate = {
  var cca, post, good : bool
  var s : world
  var x : msg
  var other : msg -> key
  var special, shown : key
  var hit, direct, early : bool

  proc g(m:msg) : coins = { return tape s m; }
  proc d(c:ct) : key option = {
    early <- early \/ earlier cca post s x c;
    hit <- hit \/ earlier cca post s x c;
    return deliver cca post s x other special c;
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

module Attempt (A:Observer) = {
  proc game(d:(world * msg) distr, cca b:bool) : bool = {
    var fresh,z,pair;
    pair <$ d;
    Gate.s <- pair.`1;
    Gate.x <- pair.`2;
    Gate.cca <- cca;
    Gate.post <- false;
    Gate.hit <- false;
    Gate.direct <- false;
    Gate.early <- false;
    Gate.good <- ready Gate.s Gate.x;
    z <- false;
    if (Gate.good) {
      Gate.other <$ dh;
      Gate.shown <$ dk;
      fresh <$ dk;
      Gate.special <- if b then Gate.shown else fresh;
      z <@ A(Gate).run(public Gate.s);
    }
    return z;
  }
}.

lemma attempt_coupling (A <: Observer {-Gate}) :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  equiv [Attempt(A).game ~ Attempt(A).game :
    ={d,cca, glob A} ==> (!Gate.hit{2} => ={res})].
proof.
move=> lossA.
proc.
seq 10 10 : (={Gate.good,Gate.s,Gate.x,Gate.cca,Gate.post,glob A,z} /\ !Gate.hit{2}).
+ by auto.
if; [by auto => /> /# | | by auto => /> /#].
call (: Gate.hit, ={Gate.s,Gate.x,Gate.other,Gate.cca,Gate.post,Gate.shown}).
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
+ by proc; auto => />; smt(deliver_except).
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

lemma gated_classify (A <: Observer {-Gate}) (flag:bool) :
  hoare [Attempt(A).game : cca = flag ==>
     Gate.hit = (Gate.direct \/ Gate.early) /\ (Gate.early => flag) /\ (Gate.hit => Gate.good)].
proof.
proc.
seq 10 : (Gate.cca = flag /\ !Gate.hit /\ !Gate.direct /\ !Gate.early).
+ by auto.
if; last by auto => /> /#.
call (: Gate.cca = flag /\ Gate.hit = (Gate.direct \/ Gate.early) /\
        (Gate.early => flag) /\ Gate.good).
+ by proc; auto.
+ by proc; auto => />; rewrite /earlier; smt().
+ by proc; auto => />; smt().
+ by proc; auto.
by auto => />; smt().
qed.

lemma attempt_distance (A <: Observer {-Gate}) (ds:(world*msg) distr) (flag:bool) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Attempt(A).game(ds,flag,true) @ &m : res] - Pr[Attempt(A).game(ds,flag,false) @ &m : res]|
    <= Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit].
proof.
move=> lossA.
have up : Pr[Attempt(A).game(ds,flag,true) @ &m : res] <=
          Pr[Attempt(A).game(ds,flag,false) @ &m : res \/ Gate.hit].
+ by byequiv (attempt_coupling A lossA) => // /#.
have lo : Pr[Attempt(A).game(ds,flag,false) @ &m : res /\ !Gate.hit] <=
          Pr[Attempt(A).game(ds,flag,true) @ &m : res].
+ byequiv (: ={d,cca,glob A} ==> (!Gate.hit{1} => ={res}))=> // [|/#].
  by symmetry; conseq (attempt_coupling A lossA) => /#.
have partition : Pr[Attempt(A).game(ds,flag,false) @ &m : res] <=
        Pr[Attempt(A).game(ds,flag,false) @ &m : res /\ !Gate.hit] +
        Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit].
+ rewrite Pr [mu_split Gate.hit]; smt(mu_sub).
move: up; rewrite Pr [mu_or] ler_norml; smt(ge0_mu).
qed.

lemma gated_split (A <: Observer {-Gate}) (ds:(world*msg) distr) (flag:bool) &m :
    Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit] <=
    Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.direct] +
    Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.early].
proof.
have hh : Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit] <=
          Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.direct \/ Gate.early].
+ have z : Pr[Attempt(A).game(ds,flag,false) @ &m :
       Gate.hit /\ !(Gate.direct \/ Gate.early)] = 0%r.
  + byphoare (_: cca = flag ==> Gate.hit /\ !(Gate.direct \/ Gate.early)) => //.
    hoare; conseq (gated_classify A flag) => /#.
  rewrite Pr [mu_split (Gate.direct \/ Gate.early)] z; smt(mu_sub).
move: hh; rewrite Pr [mu_or]; smt(ge0_mu).
qed.

lemma gated_early_cpa (A <: Observer {-Gate}) (ds:(world*msg) distr) &m :
    Pr[Attempt(A).game(ds,false,false) @ &m : Gate.early] = 0%r.
proof.
byphoare (_: !cca ==> Gate.early) => //.
hoare; conseq (gated_classify A false) => /#.
qed.

lemma attempt_bias (A <: Observer {-Gate}) (ds:(world*msg) distr) (flag:bool) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Attempt(A).game(ds,flag,true) @ &m : res])
       (Pr[Attempt(A).game(ds,flag,false) @ &m : res]) <=
    (Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.direct] +
     Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.early]) / 2%r.
proof.
move=> ll; apply bias_distance.
have h1 := attempt_distance A ds flag &m ll.
have h2 := gated_split A ds flag &m.
smt().
qed.

lemma attempt_cpa (A <: Observer {-Gate}) (ds:(world*msg) distr) &m :
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Attempt(A).game(ds,false,true) @ &m : res])
       (Pr[Attempt(A).game(ds,false,false) @ &m : res]) <=
    Pr[Attempt(A).game(ds,false,false) @ &m : Gate.direct] / 2%r.
proof.
move=> ll; have := attempt_bias A ds false &m ll.
rewrite (gated_early_cpa A ds &m); smt().
qed.

op passed (p:world*msg) = ready p.`1 p.`2.

lemma attempt_setup (A <: Observer {-Gate}) (ds:(world*msg) distr) (flag bit:bool) &m :
  is_lossless dh => is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  Pr[Attempt(A).game(ds,flag,bit) @ &m : Gate.good] = mu ds passed.
proof.
move=> lh lk ll.
byphoare (: d = ds ==> Gate.good) => //.
proc.
seq 10 : Gate.good (mu ds passed) 1%r _ 0%r true => //.
+ by wp; rnd passed; skip => />; rewrite /passed.
+ if; last by auto => /> /#.
  have loss : islossless A(Gate).run by apply (ll Gate); islossless.
  by call loss; auto => />; smt().
+ hoare; if; first by exfalso; smt().
  by auto.
qed.

lemma setup_law (ds:(world*msg) distr) :
  0%r < mu ds passed =>
  is_lossless (dcond ds passed) /\
  (forall p, p \in dcond ds passed => passed p) /\
  (forall event, mu (dcond ds passed) event = mu ds (predI passed event) / mu ds passed).
proof.
move=> h; split; first by apply dcond_ll.
split; first by move=> p; rewrite dcond_supp; smt().
by move=> event; apply dcondE.
qed.

lemma attempt_joint (A <: Observer {-Gate}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless dh => is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  bias (Pr[Attempt(A).game(ds,flag,true) @ &m : res])
       (Pr[Attempt(A).game(ds,flag,false) @ &m : res]) <=
    Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit] / 2%r /\
  Pr[Attempt(A).game(ds,flag,false) @ &m : Gate.hit] <= mu ds passed.
proof.
move=> lh lk ll; split.
+ by apply bias_distance; apply (attempt_distance A ds flag &m ll).
rewrite -(attempt_setup A ds flag false &m lh lk ll).
have z : Pr[Attempt(A).game(ds,flag,false) @ &m :
       Gate.hit /\ !Gate.good] = 0%r.
+ byphoare (_: cca = flag ==> Gate.hit /\ !Gate.good) => //.
  hoare; conseq (gated_classify A flag) => /#.
rewrite Pr [mu_split Gate.good] z; smt(mu_sub).
qed.
