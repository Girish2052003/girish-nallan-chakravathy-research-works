(* Conditioning a whole provider tape on a sequence of successful reads. *)
require import AllCore Distr DList List Real StdOrder StdRing Pool.
import RealOrder RField.

op both (p:'a -> bool) (q:'b -> bool) (xy:'a * 'b) = p xy.`1 /\ q xy.`2.

lemma condition_pair (d:'a distr) (e:'b distr) (p:'a -> bool) (q:'b -> bool) :
  dcond (d `*` e) (both p q) = dcond d p `*` dcond e q.
proof.
apply eq_distr => -[x y].
rewrite dcond1E /both /= !dprod1E !dcond1E dprodE.
by case: (p x); case: (q y) => /=.
qed.

lemma all_mass (d:'a distr) (p:'a -> bool) n :
  0 <= n => mu (dlist d n) (all p) = (mu d p)^n.
proof.
elim: n => [|n nn ih].
+ by rewrite dlist0 // dunitE /= expr0.
rewrite dlistS //= dmapE.
rewrite (@mu_eq _ _ (both p (all p))); first by move=> [x xs].
by rewrite /both (dprodE p (all p) d (dlist d n)) ih exprS //; ring.
qed.

lemma condition_tape (d:'a distr) (p:'a -> bool) n :
  0 <= n => dcond (dlist d n) (all p) = dlist (dcond d p) n.
proof.
elim: n => [|n nn ih].
+ apply eq_distr => x; rewrite !dlist0 // dcond1E dunit1E dunitE /=.
  by case: (x = []) => /=; smt().
rewrite !dlistS //= dcond_dmap.
have eq : all p \o (fun (t:'a * 'a list) => t.`1 :: t.`2) = both p (all p).
+ by apply fun_ext => -[x xs].
by rewrite eq condition_pair ih.
qed.

lemma callback_mass (d:'a distr) (rng valid test:'a -> bool) n :
  0 <= n => 0%r < mu d rng =>
  mu (dlist d n) (predI (all rng) (wins valid test)) =
    (mu d rng)^n * chance (dcond d rng) valid n *
                  mu (dcond (dcond d rng) valid) test.
proof.
move=> nn pos.
rewrite event_scale (all_mass _ _ _ nn) (condition_tape _ _ _ nn).
by rewrite (selected_mass _ _ _ _ (dcond_ll d rng pos) nn); ring.
qed.
