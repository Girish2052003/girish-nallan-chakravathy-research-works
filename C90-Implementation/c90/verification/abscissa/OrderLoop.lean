import ProjectiveTraversal

/-! Composition of the projective tests. The mathematical model
    materializes the leaf list for one coordinate and then checks its
    running product. Every leaf in that list is fresh. -/
namespace Chord.Abscissa.OrderLoop
open Chord.Affine Chord.Validation Chord.Certificates

variable {p : ℕ} [Fact p.Prime] {A n d : ZMod p}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T} {qs : List ℕ}

def update (s : ℕ → Bool) (hits : List ℕ) (q : ℕ) :=
  s q || decide (q ∈ hits)

def fresh (s : ℕ → Bool) (hits : List ℕ) :=
  decide hits.Nodup && hits.all (fun q => !s q)

/-- Check the order, skip the rest of the scan on rejection and
    compute exactly the successful leaves for this abscissa. -/
def attempt (n d : ZMod p) (qs : List ℕ) (s : ℕ → Bool) (D : XP p) : Option (List ℕ) :=
  (checked n d D (p+1)).bind fun R =>
    if R.2 ≠ 0 then none
    else if missing qs s = [] then none
    else (tree n d qs s D).bind fun hits =>
      if fresh s hits then some hits else none

def loop (n d : ZMod p) (qs : List ℕ) (s : ℕ → Bool) : List (XP p) → Bool
  | [] => false
  | D::xs =>
    match attempt n d qs s D with
    | none => false
    | some hits =>
      if stop p (covered qs s).prod hits then true
      else loop n d qs (update s hits) xs

omit [Fact p.Prime] in
theorem stop_append (p acc : ℕ) (xs ys : List ℕ) :
    stop p acc (xs++ys) =
      if stop p acc xs then true else stop p (acc*xs.prod) ys := by
  induction xs generalizing acc with
  | nil => simp [stop]
  | cons q xs ih =>
    rw [List.cons_append,stop,stop,List.prod_cons,← Nat.mul_assoc]
    split
    · simp
    · exact ih _

variable [DecidableEq G] [DecidableEq T] {D : XP p} {z : G × T}

theorem fresh_hits (nd : qs.Nodup) (s : ℕ → Bool) (z : G × T) :
    fresh s (walk qs s z) = true := by
  have nr : (missing qs s).Nodup := nd.filter _
  have nw : (walk qs s z).Nodup :=
    List.Nodup.sublist (visit_once _ _ _) (List.nodup_reverse.mpr nr)
  rw [fresh,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true]
  exact ⟨nw, fun q h => by rw [((walk_exact nd s z q).mp h).2.1]; rfl⟩

theorem exhausted (s : ℕ → Bool) (done : missing qs s = []) (zs : List (G × T)) :
    events qs s zs = [] := by
  induction zs with
  | nil => rfl
  | cons z zs ih =>
    have none : walk qs s z = [] := by simp [walk,done,visit]
    have same : record qs s z = s := by funext i; simp [record,none]
    rw [events,none,same,List.nil_append,ih]

variable (cfg : Setup C W n d) (pr : PrimeList qs) (shape : 4*qs.prod = p+1)

include cfg in
theorem branch (s : ℕ → Bool) (lift : Lift C W D z) :
    attempt n d qs s D =
      if (p+1) • z ≠ 0 then none
      else if missing qs s = [] then none
      else (tree n d qs s D).bind fun hits =>
        if fresh s hits then some hits else none := by
  have run := lift.success cfg (Nat.succ_pos p)
  unfold attempt
  rw [run.1,Option.some_bind]
  by_cases ann : (p+1) • z = 0
  · rw [if_neg (not_not.mpr (run.2.zero_test.mpr ann)),if_neg (not_not.mpr ann)]
  · rw [if_pos (mt run.2.zero_test.mp ann),if_pos ann]

include cfg pr shape in
theorem loop_exact (s : ℕ → Bool) {Ds : List (XP p)} {zs : List (G × T)}
    (aligned : List.Forall₂ (Lift C W) Ds zs) :
    loop n d qs s Ds = stop p (covered qs s).prod (events qs s (prefixOK p zs)) := by
  induction aligned generalizing s with
  | nil => rfl
  | @cons D z Ds zs lift _ ih =>
    rw [loop,branch cfg s lift]
    by_cases killed : (p+1) • z = 0
    case neg =>
      rw [if_pos killed]
      simp [prefixOK,killed,events,stop]
    rw [if_neg (not_not.mpr killed)]
    by_cases done : missing qs s = []
    · rw [if_pos done,exhausted s done]
      rfl
    have split : prefixOK p (z::zs) = z :: prefixOK p zs := by simp [prefixOK,killed]
    have product := (one_step pr.1 s z).prod_eq
    rw [List.prod_append] at product
    rw [if_neg done,tree_exact cfg pr shape s lift killed,Option.some_bind,
      if_pos (fresh_hits pr.1 s z),split,events,stop_append,product]
    change (if stop p (covered qs s).prod (walk qs s z) then true
      else loop n d qs (record qs s z) Ds) = _
    rw [ih]

include cfg pr shape in
theorem accepts_exact {Ds : List (XP p)} {zs : List (G × T)}
    (aligned : List.Forall₂ (Lift C W) Ds zs) :
    loop n d qs (fun _ => false) Ds = accepts p qs zs := by
  rw [loop_exact cfg pr shape _ aligned,accepts]
  simp [covered]

#print axioms stop_append
#print axioms fresh_hits
#print axioms exhausted
#print axioms branch
#print axioms loop_exact
#print axioms accepts_exact
end Chord.Abscissa.OrderLoop
