(* Repeating private setup draws. A rejected witness is internal only. *)
require import AllCore Distr DList List Real StdOrder StdRing Pool.
require import Chord TwoStage Failure LazyKey Fair Condition.
import RealOrder RField.

op representative (ok:'a -> bool) (xs:'a list) =
  if select_first ok xs = None then head witness xs else oget (select_first ok xs).

op batch (d:'a distr) (ok:'a -> bool) (n:int) =
  dmap (dlist d n) (representative ok).

lemma batch_lossless (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => is_lossless (batch d ok n).
proof. by move=> ll; apply dmap_ll; apply dlist_ll. qed.

lemma represent_event (ok test:'a -> bool) xs :
  0 < size xs =>
  predI ok test (representative ok xs) = wins ok test xs.
proof.
move=> nz.
rewrite /representative /wins.
have mem : head witness xs \in xs by case: xs nz => [|y ys] /=; smt().
case _: (select_first ok xs) => [|y] e /=.
+ by move: e; rewrite all_rejected; smt().
by have := first_valid ok xs y e; smt().
qed.

lemma batch_event (d:'a distr) (ok test:'a -> bool) (n:int) :
  0 < n =>
  mu (batch d ok n) (predI ok test) = mu (dlist d n) (wins ok test).
proof.
move=> nn; rewrite /batch dmapE.
apply mu_eq_support => xs hx.
by apply represent_event; rewrite (supp_dlist_size _ _ _ _ hx) /#.
qed.

lemma batch_mass (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => 0 < n =>
  mu (batch d ok n) ok = chance d ok n.
proof.
move=> ll nn.
have eq : predI ok predT = ok by apply fun_ext.
by rewrite -{2}eq batch_event // success_mass /#.
qed.

lemma batch_cond (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => 0 < n => 0%r < mu d ok =>
  dcond (batch d ok n) ok = dcond d ok.
proof.
move=> ll nn pos.
have good := chance_positive d ok n ll nn pos.
apply eq_distr => x.
rewrite dcondE batch_mass // batch_event // selected_mass // 1:/#.
by field; smt().
qed.

lemma retry_bias (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) (n:int) &m :
  is_lossless ds => is_lossless dk => 0%r < mu ds passed => 0 < n =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Guess(A).main((batch ds passed n,flag)) @ &m : res] - 1%r/2%r| =
  chance ds passed n * `|Pr[Guess(A).main((dcond ds passed,flag)) @ &m : res] - 1%r/2%r|.
proof.
move=> ls lk pos nn ll.
have l := batch_lossless ds passed n ls.
have mass := batch_mass ds passed n ls nn.
have c := batch_cond ds passed n ls nn pos.
have ok : 0%r < mu (batch ds passed n) passed.
+ by rewrite mass; apply chance_positive.
by rewrite (guess_scaling A _ flag &m l lk ok ll) mass c.
qed.

lemma retry_distance (A <: Observer {-LazyH}) (ds:(world*msg) distr) (flag:bool) (n:int) &m :
  is_lossless ds => is_lossless dk => 0%r < mu ds passed => 0 < n =>
  (forall (O <: Online {-A}), islossless O.g => islossless O.d =>
                     islossless O.h => islossless O.challenge => islossless A(O).run) =>
  `|Pr[Guess(A).main((batch ds passed n,flag)) @ &m : res] - 1%r/2%r| <=
    chance ds passed n * Pr[Lazy(A).game(dcond ds passed,flag,false) @ &m : LazyH.hit] / 2%r.
proof.
move=> ls lk pos nn ll.
have l := batch_lossless ds passed n ls.
have h := fair_distance A _ flag &m l lk ll.
by rewrite (hit_scaling A _ flag false &m l)
           (batch_mass _ _ _ ls nn) (batch_cond _ _ _ ls nn pos) in h.
qed.
