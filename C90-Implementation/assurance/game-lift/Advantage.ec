(* Public cap and explicit fair-bit result for independent setup components. *)
require import AllCore Distr StdOrder Real List FMap Chord TwoStage Failure.
require import LazyKey Fair Prefix Delay Observe Early.
import RealOrder.

lemma union_bound (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) &m :
    Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.hit] <=
    Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.direct] +
    Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.early].
proof.
have hh : Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.hit] <=
          Pr[Lazy(A).game(ds,flag,false) @ &m : LazyH.direct \/ LazyH.early].
+ have z : Pr[Lazy(A).game(ds,flag,false) @ &m :
       LazyH.hit /\ !(LazyH.direct \/ LazyH.early)] = 0%r.
  + byphoare (_: cca = flag ==> LazyH.hit /\ !(LazyH.direct \/ LazyH.early)) => //.
    hoare; conseq (lazy_classify A flag) => /#.
  rewrite Pr [mu_split (LazyH.direct \/ LazyH.early)] z; smt(mu_sub).
move: hh; rewrite Pr [mu_or]; smt(ge0_mu).
qed.

lemma phases_ll (A <: Phases {-Slots}) :
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  (forall (O <: Online {-A,-Slots}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless Stages(A,O).run).
proof.
move=> pre_ll post_ll O lg ld lh lc.
have llim : islossless Limited(O).d by proc; sp; if; [call ld; auto|auto].
have llb := pre_ll (Limited(O)) lg llim lh.
have lla := post_ll (Limited(O)) lg llim lh.
by proc; call lla; call lc; call llb; auto.
qed.

lemma two_stage_bias (A <: Phases {-Audit,-Slots,-LazyH}) (sw:world distr) (sx:msg distr)
                     (flag:bool) (a:real) &m :
  0 <= quota => 0%r <= a => (forall x, mu1 sx x <= a) =>
  is_lossless sw => is_lossless sx => is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  `|Pr[Guess(Stages(A)).main((sw `*` sx,flag)) @ &m : res] - 1%r/2%r| <=
    (Pr[Lazy(Stages(A)).game(sw `*` sx,flag,false) @ &m : LazyH.direct] +
     quota%r * a) / 2%r.
proof.
move=> cap nn atom lw lx lk pre_ll post_ll.
have ls := dprod_ll_auto _ _ lw lx.
have ll := phases_ll A pre_ll post_ll.
have h := fair_distance (Stages(A)) (sw `*` sx) flag &m ls lk ll.
have u := union_bound (Stages(A)) (sw `*` sx) flag &m.
have e := early_bound A sw sx flag a &m cap nn atom lk pre_ll post_ll.
smt().
qed.

lemma uniform_list (xs:msg list) :
  xs <> [] => uniq xs =>
  0%r <= 1%r/(size xs)%r /\ (forall x, mu1 (duniform xs) x <= 1%r/(size xs)%r).
proof.
move=> ne unique.
have nn : 0%r <= 1%r / (size xs)%r.
+ have m : head witness xs \in xs by case: xs ne unique => //=.
  have q := ge0_mu (duniform xs) (pred1 (head witness xs)).
  by rewrite (duniform1E_uniq _ _ unique) m in q.
split => // x.
by rewrite (duniform1E_uniq _ _ unique); smt().
qed.

lemma uniform_bias (A <: Phases {-Audit,-Slots,-LazyH}) (sw:world distr)
                   (xs:msg list) (flag:bool) &m :
  0 <= quota => xs <> [] => uniq xs => is_lossless sw => is_lossless dk =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).before) =>
  (forall (O <: Full {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless A(O).after) =>
  `|Pr[Guess(Stages(A)).main((sw `*` duniform xs,flag)) @ &m : res] - 1%r/2%r| <=
    (Pr[Lazy(Stages(A)).game(sw `*` duniform xs,flag,false) @ &m : LazyH.direct] +
     quota%r * (1%r / (size xs)%r)) / 2%r.
proof.
move=> cap ne uq lw lk l1 l2.
have [nn bound] := uniform_list xs ne uq.
by apply (two_stage_bias A sw _ flag _ &m cap nn bound lw (duniform_ll xs ne) lk l1 l2).
qed.
