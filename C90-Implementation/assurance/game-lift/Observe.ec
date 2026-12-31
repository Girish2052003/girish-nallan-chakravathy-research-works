(* Preserve the set of early disclosures when the online session reveals. *)
require import AllCore Distr StdOrder Real List FMap Chord TwoStage Failure LazyKey Prefix.
import RealOrder.

lemma post_not_early b s x c : request b true s x c <> Some x.
proof. by rewrite disclosed_iff /earlier. qed.
lemma freeze_early (A <: Phases {-Slots,-LazyH}) (h:bool) :
  hoare [A(Limited(LazyH)).after : LazyH.post /\ LazyH.early = h ==> LazyH.early = h].
proof.
proc (LazyH.post /\ LazyH.early = h).
+ by auto.
+ by auto.
+ by proc; auto.
+ proc; inline LazyH.d; sp; if; last by auto.
  by auto => />; smt(post_not_early).
+ by proc; auto.
qed.

lemma before_same (A <: Phases {-Audit,-Slots,-LazyH}) (x:msg) :
  equiv [A(Limited(LazyH)).before ~ A(Audit).before :
    ={pk,glob A} /\ !LazyH.post{1} /\ LazyH.x{1} = x /\
    LazyH.s{1} = Audit.s{2} /\ LazyH.cca{1} = Audit.cca{2} /\
    LazyH.cells{1} = Audit.cells{2} /\ Slots.used{1} = Audit.used{2} /\
    LazyH.early{1} = (x \in Audit.seen{2})
    ==> LazyH.early{1} = (x \in Audit.seen{2})].
proof.
proc (!LazyH.post{1} /\ LazyH.x{1} = x /\
      LazyH.s{1} = Audit.s{2} /\ LazyH.cca{1} = Audit.cca{2} /\
      LazyH.cells{1} = Audit.cells{2} /\ Slots.used{1} = Audit.used{2} /\
      LazyH.early{1} = (x \in Audit.seen{2})).
+ by auto.
+ by auto => /> /#.
+ by proc; auto.
+ proc; inline LazyH.d; sp; if; first by auto => /> /#.
  - wp; rnd; auto => />; rewrite /request; smt().
  by auto.
+ by proc; auto.
qed.
