(* Remove a private setup condition for an upper bound and commute an independent draw. *)
require import AllCore Distr StdOrder Real List FMap Chord TwoStage Failure LazyKey Prefix.
import RealOrder.

lemma gate_sub (A <: Phases {-Audit}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  Pr[Prefix(A).run(ds,flag,true) @ &m : res] <=
  Pr[Prefix(A).run(ds,flag,false) @ &m : res].
proof.
move=> lk lpre.
have ll : islossless A(Audit).before by apply (lpre Audit); islossless.
byequiv (_: ={d,cca,glob Audit,glob A} /\ !gated{2} ==> res{1} => res{2}) => //.
proc; rcondt{2} ^if; first by auto => /> /#.
seq 7 7 : (={pair,glob A,glob Audit} /\ !z{1}).
+ by auto.
if{1}.
+ conseq (_: _ ==> ={z}) => //; by sim.
by wp; call{2} ll; auto.
qed.

lemma delay_draw (A <: Phases {-Audit}) (sw:world distr) (sx:msg distr) (flag:bool) &m :
  Pr[Prefix(A).run(sw `*` sx,flag,false) @ &m : res] =
  Pr[Prefix(A).delayed(sw,sx,flag) @ &m : res].
proof.
byequiv (_: d{1} = dw{2} `*` dx{2} /\ !gated{1} /\ ={cca,glob A,glob Audit} ==> ={res}) => //.
proc; rcondt{1} ^if; first by auto => /> /#.
swap{2} 8 -6.
seq 1 2 : (pair{1} = (w{2},x{2}) /\ ={cca,glob A,glob Audit}).
+ rndsem*{2} 0; auto => /> &1 &2 _.
  have eq : dlet dw{2} (fun w => dmap dx{2} (fun x => (w,x))) = dw{2} `*` dx{2}.
  - by rewrite (dprod_dlet dw{2} dx{2}).
  by rewrite !eq; smt().
+ wp; call (_: ={pk,glob A,glob Audit} ==> ={glob Audit}); [by sim|by auto].
qed.
