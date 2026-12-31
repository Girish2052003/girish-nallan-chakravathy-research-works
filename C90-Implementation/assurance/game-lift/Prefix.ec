(* A conventional two-stage observer with a public decapsulation quota. *)
require import AllCore Distr StdOrder Real List FMap Chord TwoStage Failure LazyKey.
import RealOrder.

op quota : int.

module type Phases (O:Full) = {
  proc before(pk:pkey) : unit
  proc after(ch:ct * key) : bool
}.

module Slots = {
  var used : int
}.

module Limited (O:Online) = {
  proc g = O.g
  proc h = O.h
  proc d(c:ct) : key option = {
    var r;
    r <- None;
    if (Slots.used < quota) {
      Slots.used <- Slots.used + 1;
      r <@ O.d(c);
    }
    return r;
  }
}.

module Stages (A:Phases, O:Online) = {
  proc run(pk:pkey) : bool = {
    var ch,z;
    Slots.used <- 0;
    A(Limited(O)).before(pk);
    ch <@ O.challenge();
    z <@ A(Limited(O)).after(ch);
    return z;
  }
}.

(* These prefix oracles have no message or challenge field. *)
module Audit = {
  var s : world
  var cca : bool
  var cells : cache
  var used : int
  var seen : msg list

  proc g(m:msg) : coins = { return tape s m; }

  proc h(m:msg) : key = {
    var v,r;
    v <$ dk;
    r <- answerH cells m v;
    cells <- insert cells m v;
    return r;
  }

  proc d(c:ct) : key option = {
    var q,v,r;
    r <- None;
    if (used < quota) {
      used <- used+1;
      q <- if cca then accepted s c else None;
      if (q <> None) seen <- oget q :: seen;
      v <$ dk;
      r <- readH cells q v;
      cells <- writeH cells q v;
    }
    return r;
  }
}.

module Prefix (A:Phases) = {
  proc run(d:(world*msg) distr, cca gated:bool) : bool = {
    var pair,z;
    pair <$ d;
    Audit.s <- pair.`1;
    Audit.cca <- cca;
    Audit.cells <- empty;
    Audit.used <- 0;
    Audit.seen <- [];
    z <- false;
    if (!gated \/ passed pair) {
      A(Audit).before(public Audit.s);
      z <- pair.`2 \in Audit.seen;
    }
    return z;
  }
  proc delayed(dw:world distr, dx:msg distr, cca:bool) : bool = {
    var w,x;
    w <$ dw; Audit.s <- w;
    Audit.cca <- cca;
    Audit.cells <- empty;
    Audit.used <- 0;
    Audit.seen <- [];
    A(Audit).before(public Audit.s);
    x <$ dx;
    return x \in Audit.seen;
  }
}.

lemma prefix_bound (A <: Phases {-Audit}) :
  0 <= quota =>
  hoare [A(Audit).before :
    Audit.used = 0 /\ Audit.seen = [] ==> size Audit.seen <= quota].
proof.
move=> cap; proc (size Audit.seen <= Audit.used /\ Audit.used <= quota).
+ by auto => />.
+ by smt().
+ by proc; auto.
+ proc; sp; if; last by auto => /> /#.
  wp; rnd; auto => /> /#.
+ by proc; auto.
qed.

lemma list_mass (dx:msg distr) (s:msg list) (a:real) :
  0%r <= a => (forall x, mu1 dx x <= a) => size s <= quota =>
  mu dx (mem s) <= quota%r * a.
proof.
move=> nn bound count.
apply (ler_trans ((size s)%r*a)); first by apply mu_mem_le_mu1.
by rewrite ler_wpmul2r // le_fromint.
qed.

lemma delayed_bound (A <: Phases {-Audit}) (sw:world distr) (sx:msg distr)
                    (flag:bool) (a:real) &m :
  0 <= quota => 0%r <= a => (forall x, mu1 sx x <= a) =>
  Pr[Prefix(A).delayed(sw,sx,flag) @ &m : res] <= quota%r * a.
proof.
move=> cap nn atom.
byphoare (_: dx = sx ==> res) => //.
proc.
seq 7 : true 1%r (quota%r * a) _ 0%r (dx = sx /\ size Audit.seen <= quota).
+ by call (prefix_bound A cap); auto.
+ by trivial.
+ rnd (mem Audit.seen).
  - by skip => /> &hr sz; apply list_mass.
  by move=> *; apply mulr_ge0; [rewrite le_fromint|].
+ by hoare; exfalso.
by smt().
qed.
