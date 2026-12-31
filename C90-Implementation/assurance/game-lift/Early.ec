(* Carry the early-response probability through the private pre-stage. *)
require import AllCore Distr StdOrder Real List FMap Chord TwoStage Failure LazyKey Prefix Delay Observe.
import RealOrder.

lemma early_prefix (A <: Phases {-Audit,-Slots,-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  Pr[Lazy(Stages(A)).game(ds,flag,false) @ &m : LazyH.early] =
  Pr[Prefix(A).run(ds,flag,true) @ &m : res].
proof.
move=> lk lpost.
have ll : islossless A(Limited(LazyH)).after.
+ by apply (lpost (Limited(LazyH))); islossless.
byequiv (_: ={d,cca,glob A} /\ !b{1} /\ gated{2} ==> LazyH.early{1} = res{2}) => //.
proc.
seq 10 7 : (={glob A} /\ !b{1} /\ gated{2} /\ LazyH.good{1} = passed pair{2} /\
  LazyH.s{1} = Audit.s{2} /\ LazyH.x{1} = pair{2}.`2 /\ LazyH.cca{1} = Audit.cca{2} /\
  !LazyH.post{1} /\ !LazyH.early{1} /\ !z{2} /\ Audit.seen{2} = [] /\
  Audit.used{2} = 0 /\ Audit.cells{2} = empty).
+ by auto => />; rewrite /passed.
if; [by auto => /> /# | | by auto => /> /#].
inline Stages(A,LazyH).run LazyH.challenge.
seq 5 2 : (LazyH.early{1} = z{2}).
+ wp; exlim pair{2} => p.
  call (before_same A p.`2).
  by auto => />; rewrite /start_table; smt().
exists* LazyH.early{1}; elim* => h.
wp.
call{1} (_: LazyH.post /\ LazyH.early = h ==> LazyH.early = h).
+ by conseq ll (freeze_early A h).
by auto => /> /#.
qed.

lemma early_bound (A <: Phases {-Audit,-Slots,-LazyH}) (sw:world distr) (sx:msg distr)
                  (flag:bool) (a:real) &m :
  0 <= quota => 0%r <= a => (forall x, mu1 sx x <= a) => is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  Pr[Lazy(Stages(A)).game(sw `*` sx,flag,false) @ &m : LazyH.early] <= quota%r * a.
proof.
move=> cap nn atom lk pre_ll post_ll.
rewrite (early_prefix A _ flag &m lk post_ll).
have sub := gate_sub A (sw `*` sx) flag &m lk pre_ll.
rewrite (delay_draw A sw sx flag &m) in sub.
have h := delayed_bound A sw sx flag a &m cap nn atom.
smt().
qed.
