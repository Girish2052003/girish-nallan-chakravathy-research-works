(* Explicit rejection, a punctured H table, and classical CCA observations. *)
require import AllCore Distr StdOrder Real.
import RealOrder.

type world.
type pkey.
type msg.
type coins.
type ct.
type key.
op public : world -> pkey.
op tape : world -> msg -> coins.
op enc : world -> msg -> coins -> ct.
op recover : world -> ct -> msg option.
op code (s : world) (m : msg) = enc s m (tape s m).

(* The ciphertext type includes malformed strings. None is rejection. *)
op checked (s : world) (c : ct) =
  if recover s c = None then None else
  let m = oget (recover s c) in
  if code s m = c then Some m else None.

lemma checked_image s c m :
  checked s c = Some m => code s m = c.
proof. rewrite /checked; smt(). qed.

lemma exact_acceptance (s : world) :
  (forall m, recover s (code s m) = Some m) =>
  forall c m, checked s c = Some m <=> code s m = c.
proof.
move=> hc c m; split; first by apply checked_image.
by move=> <-; rewrite /checked hc.
qed.

lemma excluded s c x :
  c <> code s x => checked s c = Some x => false.
proof. by move=> h hc; have := checked_image s c x hc; smt(). qed.

op answer (s : world) (x : msg) (h : msg -> key) (kx : key) (c : ct) =
  if c = code s x \/ checked s c = None then None else
  let m = oget (checked s c) in
  Some (if m = x then kx else h m).

lemma off_point s x h k1 k2 c :
  answer s x h k1 c = answer s x h k2 c.
proof.
move: (excluded s c x); rewrite /answer; case: (checked s c) => [|m] //= hx.
case: (c = code s x) => //= hne.
by case: (m = x) => //#.
qed.

op di : world distr.
op dm : msg distr.
op dh : (msg -> key) distr.
op dk : key distr.

module type View = {
  proc g(m:msg) : coins
  proc d(c:ct) : key option
}.
module type Full = {
  include View
  proc h(m:msg) : key
}.
module type Passive (O:View) = {
  proc run(pk:pkey, c:ct, k:key) : bool
}.
module type Adaptive (O:Full) = {
  proc run(pk:pkey, c:ct, k:key) : bool
}.

module Table = {
  var s : world
  var x : msg
  var other : msg -> key
  var special : key
  var hit : bool

  proc g(m:msg) : coins = { return tape s m; }
  proc d(c:ct) : key option = { return answer s x other special c; }
  proc h(m:msg) : key = {
    hit <- hit \/ m = x;
    return if m = x then special else other m;
  }
}.

module Sample = {
  proc start(b:bool) : pkey * ct * key = {
    var shown, fresh;
    Table.s <$ di;
    Table.x <$ dm;
    Table.other <$ dh;
    shown <$ dk;
    fresh <$ dk;
    Table.special <- if b then shown else fresh;
    Table.hit <- false;
    return (public Table.s, code Table.s Table.x, shown);
  }
}.

module NoH (A:Passive) = {
  proc game(b:bool) : bool = {
    var p, c, k, z;
    (p,c,k) <@ Sample.start(b);
    z <@ A(Table).run(p,c,k);
    return z;
  }
}.

module CCA (A:Adaptive) = {
  proc game(b:bool) : bool = {
    var p, c, k, z;
    (p,c,k) <@ Sample.start(b);
    z <@ A(Table).run(p,c,k);
    return z;
  }
}.

lemma coupled_start :
  equiv [Sample.start ~ Sample.start : true ==>
     ={res, Table.s, Table.x, Table.other} /\ !Table.hit{1} /\ !Table.hit{2}].
proof. by proc; auto. qed.

lemma no_H (A <: Passive {-Table, -Sample}) &m :
  Pr[NoH(A).game(true) @ &m : res] = Pr[NoH(A).game(false) @ &m : res].
proof.
byequiv (: ={glob A} ==> ={res})=> //.
proc; call (: ={Table.s,Table.x,Table.other}).
+ by proc; auto.
+ by proc; auto => />; smt(off_point).
by call coupled_start; auto => />.
qed.

(* Absolute distance for an adaptive observer, even with direct access
   to H. The right-hand event is measured in the independent-key game. *)
lemma adaptive_coupling (A <: Adaptive {-Table,-Sample}) :
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).run) =>
  equiv [CCA(A).game ~ CCA(A).game :
    ={glob A} ==> (!Table.hit{2} => ={res})].
proof.
move=> lossA.
proc.
call (: Table.hit, ={Table.s,Table.x,Table.other}).
+ by proc; auto.
+ by move=> *; islossless.
+ by move=> *; proc; auto.
+ by proc; auto => />; smt(off_point).
+ by move=> *; islossless.
+ by move=> *; proc; auto.
+ by proc; auto => /> /#.
+ by move=> *; islossless.
+ by move=> *; proc; auto => /> /#.
by call coupled_start; auto => /> /#.
qed.

lemma adaptive_distance (A <: Adaptive {-Table,-Sample}) &m :
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).run) =>
  `|Pr[CCA(A).game(true) @ &m : res] - Pr[CCA(A).game(false) @ &m : res]|
    <= Pr[CCA(A).game(false) @ &m : Table.hit].
proof.
move=> lossA.
have up : Pr[CCA(A).game(true) @ &m : res] <=
          Pr[CCA(A).game(false) @ &m : res \/ Table.hit].
+ by byequiv (adaptive_coupling A lossA) => // /#.
have lo : Pr[CCA(A).game(false) @ &m : res /\ !Table.hit] <=
          Pr[CCA(A).game(true) @ &m : res].
+ byequiv (: ={glob A} ==> (!Table.hit{1} => ={res}))=> // [|/#].
  by symmetry; conseq (adaptive_coupling A lossA) => /#.
have partition : Pr[CCA(A).game(false) @ &m : res] <=
        Pr[CCA(A).game(false) @ &m : res /\ !Table.hit] +
        Pr[CCA(A).game(false) @ &m : Table.hit].
+ rewrite Pr [mu_split Table.hit]; smt(mu_sub).
move: up; rewrite Pr [mu_or] ler_norml; smt(ge0_mu).
qed.

(* Fair-coin guessing bias for a total observer. The two inputs are
   probabilities of answering "real" conditional on each challenge bit. *)
op bias (p q : real) = `|(p + (1%r - q)) / 2%r - 1%r / 2%r|.

lemma bias_distance (p q e : real) :
  `|p-q| <= e => bias p q <= e / 2%r.
proof. rewrite /bias !ler_norml; smt(). qed.

lemma no_H_bias (A <: Passive {-Table,-Sample}) &m :
  bias (Pr[NoH(A).game(true) @ &m : res]) (Pr[NoH(A).game(false) @ &m : res]) = 0%r.
proof. by rewrite (no_H A &m) /bias; smt(ler_norml normr_ge0). qed.

lemma adaptive_bias (A <: Adaptive {-Table,-Sample}) &m :
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).run) =>
  bias (Pr[CCA(A).game(true) @ &m : res]) (Pr[CCA(A).game(false) @ &m : res])
    <= Pr[CCA(A).game(false) @ &m : Table.hit] / 2%r.
proof. by move=> ll; apply bias_distance; apply (adaptive_distance A &m ll). qed.

(* Explicit failure accounting. A joint distribution records the bounded
   output bit, the ideal output bit, and an exceptional event respectively. *)
op aligned (d : (bool * bool * bool) distr) =
  forall (x : bool * bool * bool), x \in d => !x.`3 => x.`1 = x.`2.
op bounded (d : (bool * bool * bool) distr) = mu d (fun (x : bool * bool * bool) => x.`1).
op ideal (d : (bool * bool * bool) distr) = mu d (fun (x : bool * bool * bool) => x.`2).
op exceptional (d : (bool * bool * bool) distr) = mu d (fun (x : bool * bool * bool) => x.`3).

lemma exception_distance d :
  aligned d => `|bounded d - ideal d| <= exceptional d.
proof.
move=> good; rewrite /aligned in good.
have h1 : bounded d <= ideal d + exceptional d.
+ rewrite /bounded /ideal /exceptional.
  apply (ler_trans (mu d (predU (fun (x:bool*bool*bool) => x.`2)
                                  (fun (x:bool*bool*bool) => x.`3)))).
  + by apply mu_le => x hx; rewrite /predU; smt().
  by rewrite mu_or; smt(ge0_mu).
have h2 : ideal d <= bounded d + exceptional d.
+ rewrite /bounded /ideal /exceptional.
  apply (ler_trans (mu d (predU (fun (x:bool*bool*bool) => x.`1)
                                  (fun (x:bool*bool*bool) => x.`3)))).
  + by apply mu_le => x hx; rewrite /predU; smt().
  by rewrite mu_or; smt(ge0_mu).
by rewrite ler_norml; smt().
qed.

lemma bounded_transfer dr df e :
  aligned dr => aligned df => bias (ideal dr) (ideal df) <= e =>
  bias (bounded dr) (bounded df) <= e + (exceptional dr + exceptional df) / 2%r.
proof.
move=> gr gf.
move: (exception_distance dr gr) (exception_distance df gf).
rewrite /bias !ler_norml; smt().
qed.

lemma conditional_cca (A <: Adaptive {-Table,-Sample}) &m dr df :
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).run) =>
  aligned dr => aligned df =>
  ideal dr = Pr[CCA(A).game(true) @ &m : res] =>
  ideal df = Pr[CCA(A).game(false) @ &m : res] =>
  bias (bounded dr) (bounded df) <=
    Pr[CCA(A).game(false) @ &m : Table.hit] / 2%r +
    (exceptional dr + exceptional df) / 2%r.
proof.
move=> ll gr gf er ef.
apply (bounded_transfer dr df _ gr gf).
by rewrite er ef; apply (adaptive_bias A &m ll).
qed.

lemma conditional_no_H (A <: Passive {-Table,-Sample}) &m dr df :
  aligned dr => aligned df =>
  ideal dr = Pr[NoH(A).game(true) @ &m : res] =>
  ideal df = Pr[NoH(A).game(false) @ &m : res] =>
  bias (bounded dr) (bounded df) <= (exceptional dr + exceptional df) / 2%r.
proof.
move=> gr gf er ef.
have h : bias (ideal dr) (ideal df) <= 0%r by rewrite er ef (no_H_bias A &m).
have := bounded_transfer dr df 0%r gr gf h.
by smt().
qed.
