(* Single attempt with a lazy H shared by direct and decapsulation calls. *)
require import AllCore Distr StdOrder Real FMap Chord TwoStage Failure.
import RealOrder.

type cache = (msg,key) fmap.

op insert (t:cache) (m:msg) (v:key) =
  if t.[m] = None then t.[m <- v] else t.
op answerH (t:cache) (m:msg) (v:key) = oget (insert t m v).[m].

lemma first_lookup t m v :
  t.[m] = None => insert t m v = t.[m <- v] /\ answerH t m v = v.
proof. by move=> e; rewrite /answerH /insert e /= get_set_sameE. qed.

lemma repeat_lookup t m v w :
  t.[m] = Some w => insert t m v = t /\ answerH t m v = w.
proof. by move=> e; rewrite /answerH /insert e /= e. qed.

lemma other_lookup t m y v :
  y <> m => (insert t m v).[y] = t.[y].
proof. by move=> ne; rewrite /insert; case: (t.[m] = None) => //=; rewrite get_setE ne. qed.

lemma lookup_off x t u m v :
  eq_except (pred1 x) t u => m <> x =>
  eq_except (pred1 x) (insert t m v) (insert u m v) /\ answerH t m v = answerH u m v.
proof.
move=> ee ne.
have e : t.[m] = u.[m] by move: ee; rewrite eq_exceptP /pred1; smt().
rewrite /answerH /insert e; case: (u.[m] = None) => /=.
+ by rewrite !get_set_sameE; smt(eq_except_set_eq).
by rewrite e.
qed.

op request (cca post:bool) (s:world) (x:msg) (c:ct) =
  if !cca \/ (post /\ c = code s x) then None else accepted s c.

lemma disclosed_iff cca post s x c :
  request cca post s x c = Some x <=> earlier cca post s x c.
proof. rewrite /request /earlier; smt(response_match). qed.

op writeH (t:cache) (q:msg option) (v:key) =
  if q = None then t else insert t (oget q) v.
op readH (t:cache) (q:msg option) (v:key) =
  if q = None then None else Some (answerH t (oget q) v).

lemma indirect_off x t u q v :
  eq_except (pred1 x) t u => q <> Some x =>
  eq_except (pred1 x) (writeH t q v) (writeH u q v) /\ readH t q v = readH u q v.
proof.
case: q => [|m] /=; rewrite /writeH /readH /=; smt(lookup_off).
qed.

op start_table (b:bool) (x:msg) (v:key) : cache =
  if b then empty.[x <- v] else empty.

lemma same_off x b b' v :
  eq_except (pred1 x) (start_table b x v) (start_table b' x v).
proof.
rewrite eq_exceptP /pred1 /start_table => y ne.
by case: b; case: b' => //=; rewrite get_setE ne.
qed.

module LazyH = {
  var cca, post, good : bool
  var s : world
  var x : msg
  var cells : cache
  var shown : key
  var direct, early, hit : bool

  proc g(m:msg) : coins = { return tape s m; }

  proc d(c:ct) : key option = {
    var q,v,r;
    q <- request cca post s x c;
    early <- early \/ q = Some x;
    hit <- hit \/ q = Some x;
    v <$ dk;
    r <- readH cells q v;
    cells <- writeH cells q v;
    return r;
  }

  proc h(m:msg) : key = {
    var v,r;
    direct <- direct \/ m = x;
    hit <- hit \/ m = x;
    v <$ dk;
    r <- answerH cells m v;
    cells <- insert cells m v;
    return r;
  }

  proc challenge() : ct * key = {
    post <- true;
    return (code s x, shown);
  }
}.

module Lazy (A:Observer) = {
  proc game(d:(world * msg) distr, cca b:bool) : bool = {
    var z,pair;
    pair <$ d;
    LazyH.s <- pair.`1;
    LazyH.x <- pair.`2;
    LazyH.cca <- cca;
    LazyH.post <- false;
    LazyH.hit <- false;
    LazyH.direct <- false;
    LazyH.early <- false;
    LazyH.good <- ready LazyH.s LazyH.x;
    z <- false;
    if (LazyH.good) {
      LazyH.shown <$ dk;
      LazyH.cells <- start_table b LazyH.x LazyH.shown;
      z <@ A(LazyH).run(public LazyH.s);
    }
    return z;
  }
}.

lemma lazy_coupling (A <: Observer {-LazyH}) :
  is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  equiv [Lazy(A).game ~ Lazy(A).game :
    ={d,cca, glob A} ==> (!LazyH.hit{2} => ={res})].
proof.
move=> lk lossA.
proc.
seq 10 10 : (={LazyH.good,LazyH.s,LazyH.x,LazyH.cca,LazyH.post,glob A,z} /\ !LazyH.hit{2}).
+ by auto.
if; [by auto => /> /# | | by auto => /> /#].
call (: LazyH.hit,
  ={LazyH.s,LazyH.x,LazyH.cca,LazyH.post,LazyH.shown} /\
  eq_except (pred1 LazyH.x{2}) LazyH.cells{1} LazyH.cells{2}).
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
+ by proc; auto => />; smt(indirect_off).
+ by move=> *; islossless.
+ by move=> *; proc; auto => /> /#.
+ by proc; auto => />; smt(lookup_off).
+ by move=> *; islossless.
+ by move=> *; proc; auto => /> /#.
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
by auto => />; smt(same_off).
qed.

lemma miss_law (m':msg) (p:key -> bool) :
  phoare [LazyH.h : m = m' /\ LazyH.cells.[m'] = None ==>
          p res /\ LazyH.cells.[m'] = Some res] = (mu dk p).
proof.
proc; wp; rnd p; wp; skip => /> &m e; smt(first_lookup get_set_sameE).
qed.

lemma cache_law (m':msg) (k:key) :
  is_lossless dk =>
  phoare [LazyH.h : m = m' /\ LazyH.cells.[m'] = Some k ==>
          res = k /\ LazyH.cells.[m'] = Some k] = 1%r.
proof.
move=> lk; proc; auto => />; smt(repeat_lookup).
qed.

lemma d_law (q:msg option) (v:key) :
  hoare [LazyH.d : request LazyH.cca LazyH.post LazyH.s LazyH.x c = q /\
                    (q <> None => LazyH.cells.[oget q] = Some v) ==>
                   res = (if q = None then None else Some v)].
proof.
proc; auto => />; rewrite /readH; smt(repeat_lookup).
qed.

lemma lazy_classify (A <: Observer {-LazyH}) (flag:bool) :
  hoare [Lazy(A).game : cca = flag ==>
     LazyH.hit = (LazyH.direct \/ LazyH.early) /\ (LazyH.early => flag) /\ (LazyH.hit => LazyH.good)].
proof.
proc.
seq 10 : (LazyH.cca = flag /\ !LazyH.hit /\ !LazyH.direct /\ !LazyH.early).
+ by auto.
if; last by auto => /> /#.
call (: LazyH.cca = flag /\ LazyH.hit = (LazyH.direct \/ LazyH.early) /\
        (LazyH.early => flag) /\ LazyH.good).
+ by proc; auto.
+ by proc; auto => />; rewrite /request; smt().
+ by proc; auto => />; smt().
+ by proc; auto.
by auto => />; smt().
qed.

lemma lazy_distance (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless dk =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Lazy(A).game(ds,flag,true) @ &m : res] - Pr[Lazy(A).game(ds,flag,false) @ &m : res]|
    <= Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.hit].
proof.
move=> lk lossA.
have up : Pr[Lazy(A).game(ds,flag,true) @ &m : res] <=
          Pr[Lazy(A).game(ds,flag,false) @ &m : res \/ LazyH.hit].
+ by byequiv (lazy_coupling A lk lossA) => // /#.
have lo : Pr[Lazy(A).game(ds,flag,false) @ &m : res /\ !LazyH.hit] <=
          Pr[Lazy(A).game(ds,flag,true) @ &m : res].
+ byequiv (: ={d,cca,glob A} ==> (!LazyH.hit{1} => ={res}))=> // [|/#].
  by symmetry; conseq (lazy_coupling A lk lossA) => /#.
have partition : Pr[Lazy(A).game(ds,flag,false) @ &m : res] <=
        Pr[Lazy(A).game(ds,flag,false) @ &m : res /\ !LazyH.hit] +
        Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.hit].
+ rewrite Pr [mu_split LazyH.hit]; smt(mu_sub).
move: up; rewrite Pr [mu_or] ler_norml; smt(ge0_mu).
qed.
