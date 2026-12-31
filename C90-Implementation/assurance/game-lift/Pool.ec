(* Exact law of first acceptance in a fixed independent pool. *)
require import AllCore Distr DList List Real StdOrder StdRing.
import RealOrder RField.

op select_first (ok:'a -> bool) (xs:'a list) =
  ohead (filter ok xs).

op wins (ok test:'a -> bool) (xs:'a list) =
  select_first ok xs <> None /\ test (oget (select_first ok xs)).

lemma select_nil (ok:'a -> bool) : select_first ok [] = None.
proof. by rewrite /select_first. qed.

lemma select_cons (ok:'a -> bool) x xs :
  select_first ok (x::xs) = if ok x then Some x else select_first ok xs.
proof. by rewrite /select_first /=; case: (ok x). qed.

lemma first_valid (ok:'a -> bool) (xs:'a list) x :
  select_first ok xs = Some x => x \in xs /\ ok x.
proof.
elim: xs => [|y ys ih]; first by rewrite select_nil.
by rewrite select_cons /=; case: (ok y); smt().
qed.

lemma all_rejected (ok:'a -> bool) (xs:'a list) :
  select_first ok xs = None <=> forall x, x \in xs => !ok x.
proof.
elim: xs => [|y ys ih]; first by rewrite select_nil /=.
by rewrite select_cons /=; case: (ok y); smt().
qed.

lemma first_step (ok test:'a -> bool) x xs :
  wins ok test (x::xs) = ((ok x /\ test x) \/ (!ok x /\ wins ok test xs)).
proof. by rewrite /wins select_cons; case: (ok x). qed.

lemma step_mass (d:'a distr) (ok test:'a -> bool) (n:int) :
  is_lossless d => 0 <= n =>
  mu (dlist d (n+1)) (wins ok test) =
    mu d (predI ok test) + (1%r - mu d ok) * mu (dlist d n) (wins ok test).
proof.
move=> ll nn.
rewrite dlistS //= dmapE.
pose now := fun (xy:'a * 'a list) => predI ok test xy.`1.
pose later := fun (xy:'a * 'a list) => predC ok xy.`1 /\ wins ok test xy.`2.
rewrite (@mu_eq _ _ (predU now later)).
+ by move=> [x xs] /=; rewrite first_step /predU /now /later.
rewrite mu_disjointL; first by rewrite /now /later; smt().
by rewrite /now /later (dprodEl d (dlist d n) (predI ok test)) (dprodE (predC ok) (wins ok test) d (dlist d n)) mu_not (dlist_ll _ _ ll) ll; ring.
qed.

op chance (d:'a distr) (ok:'a -> bool) (n:int) = 1%r - (1%r - mu d ok)^n.

lemma success_mass (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => 0 <= n =>
  mu (dlist d n) (wins ok predT) = chance d ok n.
proof.
move=> ll; elim: n => [|n nn ih].
+ by rewrite dlist0 // dunitE /wins select_nil /chance expr0 /=.
rewrite (step_mass _ _ _ _ ll nn) ih /chance exprS //.
have -> : predI ok predT = ok by apply fun_ext.
by ring.
qed.

lemma all_miss_mass (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => 0 <= n =>
  mu (dlist d n) (fun xs => select_first ok xs = None) = (1%r - mu d ok)^n.
proof.
move=> ll nn.
rewrite (@mu_eq _ _ (predC (wins ok predT))) 1:/# mu_not (dlist_ll _ _ ll).
by rewrite success_mass // /chance; ring.
qed.

lemma event_scale (d:'a distr) (ok test:'a -> bool) :
  mu d (predI ok test) = mu d ok * mu (dcond d ok) test.
proof.
rewrite dcondE.
case: (mu d ok = 0%r) => z.
+ have e : mu d (predI ok test) <= mu d ok by apply mu_sub => x _ /#.
  smt(ge0_mu).
by field.
qed.

lemma selected_mass (d:'a distr) (ok test:'a -> bool) (n:int) :
  is_lossless d => 0 <= n =>
  mu (dlist d n) (wins ok test) = chance d ok n * mu (dcond d ok) test.
proof.
move=> ll; elim: n => [|n nn ih].
+ by rewrite dlist0 // dunitE /wins select_nil /chance expr0 /=.
rewrite (step_mass _ _ _ _ ll nn) ih /chance exprS // event_scale.
by ring.
qed.

lemma chance_positive (d:'a distr) (ok:'a -> bool) (n:int) :
  is_lossless d => 0 < n => 0%r < mu d ok => 0%r < chance d ok n.
proof.
move=> ll nn pos.
rewrite -(success_mass _ _ _ ll _) 1:/# (_ : n = (n-1)+1) 1:/# (step_mass _ _ _ _ ll _) 1:/#.
have -> : predI ok predT = ok by apply fun_ext.
have h : 0%r <= (1%r - mu d ok) * mu (dlist d (n - 1)) (wins ok predT).
+ by apply mulr_ge0; [smt(le1_mu)|apply ge0_mu].
smt().
qed.
