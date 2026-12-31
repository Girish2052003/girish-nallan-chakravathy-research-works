import Existence

namespace Chord.Validation
variable {G : Type} [AddGroup G] [DecidableEq G]

/-- Full successful traversal, before stopping on the first strict bound.
    A zero child is pruned. The right half is visited first, with scalar
    the product of the opposite half. Fuel is sufficient at list length. -/
def visit : ℕ → List ℕ → G → List ℕ
  | 0, _, _ => []
  | n+1, qs, y =>
    if y = 0 then [] else if qs.length ≤ 1 then qs else
    let l := qs.take (qs.length / 2)
    let r := qs.drop (qs.length / 2)
    visit n r (l.prod • y) ++ visit n l (r.prod • y)

omit [DecidableEq G] in
theorem merge_exact {l r : List ℕ} {y : G} {q : ℕ}
    (nd : (l ++ r).Nodup) :
    (q ∈ r ∧ (r.erase q).prod • l.prod • y ≠ 0 ∨
     q ∈ l ∧ (l.erase q).prod • r.prod • y ≠ 0) ↔
    q ∈ l ++ r ∧ ((l ++ r).erase q).prod • y ≠ 0 := by
  by_cases h : q ∈ l
  · have no := List.disjoint_left.mp (List.nodup_append.mp nd).2.2 h
    rw [List.erase_append_left r h,List.prod_append,Nat.mul_comm,mul_nsmul]
    simp [h,no]
  · rw [List.erase_append_right r h,List.prod_append,mul_nsmul]
    simp [h]

theorem visit_exact (n : ℕ) {qs : List ℕ} (y : G) (q : ℕ)
    (room : qs.length ≤ n) (nd : qs.Nodup) :
    q ∈ visit n qs y ↔ q ∈ qs ∧ (qs.erase q).prod • y ≠ 0 := by
  induction n generalizing qs y with
  | zero =>
    have : qs = [] := List.eq_nil_of_length_eq_zero (by omega)
    simp [this,visit]
  | succ n ih =>
    rw [visit]
    split
    · subst y
      simp
    next nz =>
      split
      next small =>
        cases qs with
        | nil => simp
        | cons a t =>
          have : t = [] := List.eq_nil_of_length_eq_zero (by rw [List.length_cons] at small; omega)
          subst t
          by_cases h : q = a
          · subst q; simp [nz]
          · simp [h]
      next big =>
        let l := qs.take (qs.length/2)
        let r := qs.drop (qs.length/2)
        have eq : l ++ r = qs := List.take_append_drop _ _
        have both : (l ++ r).Nodup := eq.symm ▸ nd
        obtain ⟨hl,hr,_⟩ := List.nodup_append.mp both
        have lenl : l.length ≤ n := by unfold l; rw [List.length_take]; omega
        have lenr : r.length ≤ n := by unfold r; rw [List.length_drop]; omega
        change q ∈ visit n r (l.prod • y) ++ visit n l (r.prod • y) ↔ _
        rw [List.mem_append,ih _ lenr hr,ih _ lenl hl,merge_exact both,eq]

#print axioms merge_exact
#print axioms visit_exact
end Chord.Validation
