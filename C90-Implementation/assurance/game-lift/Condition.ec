(* Factor the probability of setup from every successful-run response law. *)
require import AllCore Distr StdOrder Real DBool Chord TwoStage Failure LazyKey Fair.
import RealOrder Biased.

op branch (d:(world*msg) distr) (good:bool) =
  if good then dcond d passed else dcond d (predC passed).

module Mixture (A:Observer) = {
  proc game(d:(world*msg) distr, cca b:bool) : bool = {
    var good,z;
    good <$ dbiased (mu d passed);
    z <@ Lazy(A).game(branch d good, cca, b);
    return z;
  }
}.

lemma mixture_equiv (A <: Observer {-LazyH}) :
  equiv [Lazy(A).game ~ Mixture(A).game :
    ={d,cca,b,glob A,glob LazyH} /\ is_lossless d{1} ==> ={res,glob LazyH,glob A}].
proof.
proc; inline Mixture(A).game Lazy(A).game.
swap{2} 3 -2; swap{2} 4 -2.
seq 1 5 : (={pair,glob A,glob LazyH} /\ cca{1} = cca0{2} /\ b{1} = b0{2}).
+ rndsem*{2} 2.
  auto => /> &2 ll.
  have fact := marginal_sampling_pred d{2} passed ll.
  have id : (fun g => dmap (branch d{2} g) (fun p => p)) = branch d{2}.
  + by apply fun_ext => g /=; rewrite dmap_id.
  by rewrite id -fact.
+ by wp; sim.
qed.

lemma mixture_pr (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag bit:bool)
                (event:bool -> bool -> bool) &m :
  is_lossless ds => !event false false =>
  Pr[Lazy(A).game(ds,flag,bit) @ &m : event res LazyH.hit] =
     mu ds passed * Pr[Lazy(A).game(dcond ds passed,flag,bit) @ &m : event res LazyH.hit].
proof.
move=> ls zero.
have -> : Pr[Lazy(A).game(ds,flag,bit) @ &m : event res LazyH.hit] =
          Pr[Mixture(A).game(ds,flag,bit) @ &m : event res LazyH.hit].
+ by byequiv (mixture_equiv A) => // /#.
byphoare (_: d = ds /\ cca = flag /\ b = bit /\
  glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m} ==> event res LazyH.hit) => //.
proc.
seq 1 : good (mu ds passed)
  Pr[Lazy(A).game(dcond ds passed,flag,bit) @ &m : event res LazyH.hit]
  _ 0%r (d = ds /\ cca = flag /\ b = bit /\
  glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m}); 1:by auto.
+ by rnd (pred1 true); skip => />; rewrite dbiased1E clamp_id; smt(ge0_mu le1_mu).
+ call (_: d = dcond ds passed /\ cca = flag /\ b = bit /\
    glob A = (glob A){m} /\ glob LazyH = (glob LazyH){m} ==> event res LazyH.hit).
  + bypr=> &m0; rewrite Pr[mu_ge0] /= => h.
    by byequiv (_: ={d,cca,b,glob A,glob LazyH} ==> ={res,LazyH.hit}) => //; sim.
  by auto => />; rewrite /branch.
+ hoare; inline Lazy(A).game.
  rcondf ^if; first by auto => />; rewrite /branch /=; rewrite /passed /predC; smt(dcond_supp).
  by auto => />.
by smt().
qed.

lemma hit_scaling (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag bit:bool) &m :
  is_lossless ds =>
  Pr[Lazy(A).game(ds,flag,bit) @ &m : LazyH.hit] =
     mu ds passed * Pr[Lazy(A).game(dcond ds passed,flag,bit) @ &m : LazyH.hit].
proof.
by move=> ls; apply (mixture_pr A ds flag bit (fun _ h => h) &m ls).
qed.

lemma response_scaling (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag bit:bool) &m :
  is_lossless ds =>
  Pr[Lazy(A).game(ds,flag,bit) @ &m : res] =
     mu ds passed * Pr[Lazy(A).game(dcond ds passed,flag,bit) @ &m : res].
proof.
by move=> ls; apply (mixture_pr A ds flag bit (fun z _ => z) &m ls).
qed.

lemma guess_scaling (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless ds => is_lossless dk => 0%r < mu ds passed =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Guess(A).main((ds,flag)) @ &m : res] - 1%r/2%r| =
  mu ds passed * `|Pr[Guess(A).main((dcond ds passed,flag)) @ &m : res] - 1%r/2%r|.
proof.
move=> ls lk pos ll.
have eqv : forall ds', is_lossless ds' =>
  `|Pr[Lazy(A).game(ds',flag,true) @ &m : res] - Pr[Lazy(A).game(ds',flag,false) @ &m : res]| =
   2%r * `|Pr[Guess(A).main((ds',flag)) @ &m : res] - 1%r/2%r|.
+ move=> ds' ls'.
  have l := fresh_lossless A ds' flag &m ls' lk ll.
  have e := Toss.pr_AdvLR_AdvRndLR (RealKey(A)) (FreshKey(A)) &m (ds',flag) l.
  by rewrite (real_branch A ds' flag &m) (fresh_branch A ds' flag &m) in e.
have once := eqv ds ls.
have success := eqv (dcond ds passed) (dcond_ll ds passed pos).
rewrite (response_scaling A ds flag true &m ls) (response_scaling A ds flag false &m ls) in once.
have distrib : forall (x y z:real), x*y - x*z = x*(y-z) by move=> x y z; ring.
have nn : 0%r <= mu ds passed by smt().
move: once; rewrite distrib normrM success (ger0_norm _ nn).
smt().
qed.

lemma zero_setup (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
  is_lossless ds => is_lossless dk => mu ds passed = 0%r =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  Pr[Guess(A).main((ds,flag)) @ &m : res] = 1%r/2%r.
proof.
move=> ls lk zero ll.
have h := fair_distance A ds flag &m ls lk ll.
by rewrite (hit_scaling A ds flag false &m ls) zero ler_norml in h; smt().
qed.
