import Enumeration

namespace Chord.Validation
open Chord.Certificates

variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
    {p : ℕ} {qs : List ℕ} {xs : List (G × T)}

/-- Embed a point on the curve as (x,0) and one on the twist as (0,y).
    The argument even allows both coordinates to be nonzero. -/
theorem one_leaf (shape : 4*qs.prod = p+1)
    {q : ℕ} (hq : q ∈ qs) {z : G × T} (kill : (p+1) • z = 0)
    (det : (4*(qs.erase q).prod) • z ≠ 0) : Leaf G p q ∨ Leaf T p q := by
  let k := 4*(qs.erase q).prod
  have eq : k*q = p+1 := by
    have d := (List.perm_cons_erase hq).prod_eq
    rw [List.prod_cons,Nat.mul_comm] at d
    unfold k
    rw [Nat.mul_assoc,←d,shape]
  by_cases a : k • z.1 = 0
  · have b : k • z.2 ≠ 0 := by
      intro h
      exact det (Prod.ext a h)
    exact Or.inr ⟨z.2,k,eq,congrArg Prod.snd kill,b⟩
  · exact Or.inl ⟨z.1,k,eq,congrArg Prod.fst kill,a⟩

variable [DecidableEq G] [DecidableEq T] [Fintype G] [Fintype T]

def found (qs : List ℕ) (xs : List (G × T)) :=
  covered qs (scan qs (fun _ => false) xs)

theorem mixed_sound (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p)
    (kill : ∀ z ∈ xs, (p+1) • z = 0)
    (bound : 4*p < (found qs xs).prod ^ 2) :
    Fintype.card G = p+1 ∧ Fintype.card T = p+1 := by
  rw [pow_two] at bound
  refine valid_order pr (pr.1.filter _) (fun _ h => (List.mem_filter.mp h).1) ?_ sum hasse bound
  intro q hq
  obtain ⟨mem,h⟩ := List.mem_filter.mp hq
  rcases (scan_exact pr.1 _ _ _).mp h with f | ⟨_,z,hz,nz⟩
  · contradiction
  · exact one_leaf shape mem (kill z hz) nz

omit [Fintype T] in
theorem mixed_complete (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (card : Fintype.card G = p+1) (e : Enumeration G p (xs.map Prod.fst)) :
    found qs xs = qs := by
  apply List.filter_eq_self.mpr
  intro q hq
  obtain ⟨x,hx,nz⟩ := hit pr shape card e hq
  obtain ⟨z,hz,rfl⟩ := List.mem_map.mp hx
  apply (scan_exact pr.1 _ _ _).mpr
  exact Or.inr ⟨hq,z,hz,fun h => nz (congrArg Prod.fst h)⟩

#print axioms one_leaf
#print axioms mixed_sound
#print axioms mixed_complete
end Chord.Validation
