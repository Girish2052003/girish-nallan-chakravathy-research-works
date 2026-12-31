(* Carry the exact sampler law into a classical game. The observer sees
   only completed setup. decode may include an additional independent G. *)
require import AllCore Distr StdOrder Real DBool Chord TwoStage Failure.
require import LazyKey Fair Condition KeyPool MessagePool Joint.
import RealOrder Biased.

type decoder = selected -> (world * msg) distr.

op induced (d:raw distr) (make:decoder) =
  dlet (dcond d success) (fun u => make (chosen u)).

lemma induced_eq (k:tapeK distr) (m:tapeM distr) (make:decoder) :
  0%r < mu m rngM => 0%r < mu (raw_law k m) success =>
  induced (raw_law k m) make = dlet (filtered k m) make.
proof.
move=> q p; rewrite -(conditional_inputs k m q p) dlet_dmap.
by trivial.
qed.

module Staged (A:Observer) = {
  proc game(d:raw distr, make:decoder, cca b:bool) : bool = {
    var u,z;
    u <$ d;
    z <- false;
    if (success u) {
      z <@ Lazy(A).game(make (chosen u),cca,b);
    }
    return z;
  }

  proc mix(d:raw distr, make:decoder, cca b:bool) : bool = {
    var good,z;
    good <$ dbiased (mu d success);
    z <@ game((if good then dcond d success else dcond d (predC success)),make,cca,b);
    return z;
  }
}.

lemma staged_equiv (A <: Observer {-LazyH}) :
  equiv [Staged(A).game ~ Staged(A).mix :
    ={d,make,cca,b,glob A,glob LazyH} /\ is_lossless d{1} ==> ={res}].
proof.
proc; inline Staged(A).game.
swap{2} 3 -2; swap{2} 4 -2; swap{2} 5 -2.
seq 1 6 : (={u,glob A,glob LazyH} /\ make{1} = make0{2} /\
           cca{1} = cca0{2} /\ b{1} = b0{2}).
+ rndsem*{2} 3.
  auto => /> &2 ll.
  pose fn := fun g => if g then dcond d{2} success else dcond d{2} (predC success).
  have fact := marginal_sampling_pred d{2} success ll.
  have id : (fun g => dmap (fn g) (fun p => p)) = fn.
  + by apply fun_ext => g /=; rewrite dmap_id.
  by rewrite id -fact.
+ by wp; sim.
qed.

lemma staged_mass (A <: Observer {-LazyH}) (ds:raw distr) (f:decoder) (flag bit:bool) &m :
  is_lossless ds =>
  Pr[Staged(A).game(ds,f,flag,bit) @ &m : res] =
     mu ds success * Pr[Staged(A).game(dcond ds success,f,flag,bit) @ &m : res].
proof.
move=> ls.
have -> : Pr[Staged(A).game(ds,f,flag,bit) @ &m : res] =
          Pr[Staged(A).mix(ds,f,flag,bit) @ &m : res].
+ by byequiv (staged_equiv A) => // /#.
byphoare (_: d = ds /\ make = f /\ cca = flag /\ b = bit /\
  glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m} ==> res) => //.
proc.
seq 1 : good (mu ds success)
  Pr[Staged(A).game(dcond ds success,f,flag,bit) @ &m : res]
  _ 0%r (d = ds /\ make = f /\ cca = flag /\ b = bit /\
  glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m}); 1:by auto.
+ by rnd (pred1 true); skip => />; rewrite dbiased1E clamp_id; smt(ge0_mu le1_mu).
+ call (_: d = dcond ds success /\ make = f /\ cca = flag /\ b = bit /\
    glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m} ==> res).
  + bypr=> &m0; rewrite Pr[mu_ge0] /= => h.
    by byequiv (_: ={d,make,cca,b,glob A,glob LazyH} ==> ={res}) => //; sim.
  by auto => />.
+ hoare; inline Staged(A).game.
  rcondf ^if; first by auto => />; rewrite /predC; smt(dcond_supp).
  by auto.
by smt().
qed.

lemma staged_success (A <: Observer {-LazyH}) (ds:raw distr) (f:decoder) (flag bit:bool) &m :
  Pr[Staged(A).game(dcond ds success,f,flag,bit) @ &m : res] =
  Pr[Lazy(A).game(induced ds f,flag,bit) @ &m : res].
proof.
byequiv (_: d{1} = dcond ds success /\ make{1} = f /\ d{2} = induced ds f /\
           ={cca,b,glob A,glob LazyH} ==> ={res}) => //.
proc; rcondt{1} ^if. auto => />.
+ by move=> u; rewrite dcond_supp; move=> [_ h].
inline Lazy(A).game.
seq 6 1 : (={pair,glob A,glob LazyH} /\ cca0{1} = cca{2} /\ b0{1} = b{2}).
+ swap{1} 4 -3; swap{1} 5 -3.
  rndsem*{1} 2.
  auto => />.
  have id : (fun u => dmap (f (chosen u)) (fun p => p)) = (fun u => f (chosen u)).
  + by apply fun_ext => u /=; rewrite dmap_id.
  by rewrite id /induced.
+ by wp; sim.
qed.
