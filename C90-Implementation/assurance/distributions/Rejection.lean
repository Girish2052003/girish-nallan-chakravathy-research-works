import FiniteLaw
import Selection

/-! Exact distribution of the first accepted entry from n independent
    uniform draws. We use Selection.first and its explicit fiber maps. -/
namespace Chord.Rejection
open Fintype Chord.Counting
open scoped Classical
noncomputable section

variable {A : Type} (good : A → Bool) (n : ℕ)

abbrev Yes := {a // good a = true}
abbrev No := {a // good a = false}
def pick (v : List.Vector A n) : Option A := Selection.first good v.val

def flatten (a : Option A) :
    Fiber (pick good n) a ≃ {xs : List A // xs.length = n ∧ Selection.first good xs = a} where
  toFun := fun v => ⟨v.1.1,v.1.2,v.2⟩
  invFun := fun u => ⟨⟨u.1,u.2.1⟩,u.2.2⟩
  left_inv := fun _ => rfl
  right_inv := fun _ => rfl

def convertMatch {B C : Type} (m : Selection.Match B C) : B ≃ C where
  toFun := m.forward
  invFun := m.backward
  left_inv := m.left
  right_inv := m.right

theorem first_eligible (xs : List A) {x : A} (h : Selection.first good xs = some x) :
    good x = true := by
  induction xs with
  | nil => simp [Selection.first] at h
  | cons a xs ih =>
    cases t : good a with
    | false => exact ih (by simpa [Selection.first,t] using h)
    | true =>
      have e : a = x := by simpa [Selection.first,t] using h
      exact e ▸ t

variable [Fintype A]

theorem partition : card (No good) = card A - card (Yes good) := by
  have same := Equiv.subtypeEquivRight
    (p := fun a => good a = false) (q := fun a => ¬good a = true)
    (fun a => by cases good a <;> simp)
  exact (card_congr same).trans (card_subtype_compl (fun a => good a = true))

theorem failure_count : points (pick good n) none = card (No good)^n := by
  let e : Fiber (pick good n) none ≃ List.Vector (No good) n :=
    (flatten good n none).trans (convertMatch (Selection.failures n good))
  rw [count_via _ _ e,vector_card]

theorem no_mass {x : A} (bad : good x = false) : mass (pick good n) (some x) = 0 := by
  apply mass_zero
  intro v hit
  have e := first_eligible good v.val hit
  simp [bad] at e

theorem equal_points {x y : A} (hx : good x = true) (hy : good y = true) :
    points (pick good n) (some x) = points (pick good n) (some y) :=
  points_transport _ _ _ _ ((flatten good n (some x)).trans
    ((convertMatch (Selection.exchange n hx hy)).trans (flatten good n (some y)).symm))

theorem equal_mass {x y : A} (hx : good x = true) (hy : good y = true) :
    mass (pick good n) (some x) = mass (pick good n) (some y) := by
  rw [mass,mass,equal_points good n hx hy]

theorem failure : mass (pick good n) none = ((card (No good) : ℚ)/card A)^n := by
  rw [mass,failure_count,vector_card,div_pow,Nat.cast_pow,Nat.cast_pow]

theorem failure_strict {x : A} (hx : good x = true) (budget : 0 < n) :
    mass (pick good n) none < 1 := by
  have e : Nonempty A := ⟨x⟩
  have y : Nonempty (Yes good) := ⟨⟨x,hx⟩⟩
  have few : card (No good) < card A := by
    have := Fintype.card_pos (α := A)
    have := Fintype.card_pos (α := Yes good)
    rw [partition]
    omega
  rw [mass,failure_count,vector_card]
  exact (div_lt_one (Nat.cast_pos.mpr (Nat.pow_pos Fintype.card_pos))).mpr
    (Nat.cast_lt.mpr (Nat.pow_lt_pow_left few (Nat.ne_of_gt budget)))

theorem mass_partition {x : A} (hx : good x = true) :
    mass (pick good n) none + card (Yes good) * mass (pick good n) (some x) = 1 := by
  have e : Nonempty A := ⟨x⟩
  have v : Nonempty (List.Vector A n) := ⟨⟨List.replicate n x,List.length_replicate⟩⟩
  have t := total_mass (pick good n)
  rw [Fintype.sum_option,← Fintype.sum_subtype_add_sum_subtype (fun a => good a = true)] at t
  have y : (∑ a : Yes good, mass (pick good n) (some a.1)) =
      card (Yes good) * mass (pick good n) (some x) := by
    calc
      _ = ∑ _a : Yes good, mass (pick good n) (some x) :=
        Finset.sum_congr rfl (fun a _ => equal_mass good n a.2 hx)
      _ = _ := by rw [Finset.sum_const,Finset.card_univ,nsmul_eq_mul]
  have z : (∑ a : {a // ¬good a = true}, mass (pick good n) (some a.1)) = 0 :=
    Finset.sum_eq_zero (fun a _ => no_mass good n (Bool.eq_false_iff.mpr a.2))
  rw [y,z,add_zero] at t
  exact t

/-- This includes the zero-budget case, whose success probability is zero. -/
theorem hit {x : A} (hx : good x = true) :
    mass (pick good n) (some x) = (1 - mass (pick good n) none) / card (Yes good) := by
  have y : Nonempty (Yes good) := ⟨⟨x,hx⟩⟩
  apply (eq_div_iff (ne_of_gt (weight_pos (Yes good)))).mpr
  rw [mul_comm,eq_sub_iff_add_eq,add_comm]
  exact mass_partition good n hx

/-- Conditional probability of each eligible value, given a successful draw. -/
theorem conditioned {x : A} (hx : good x = true) (budget : 0 < n) :
    mass (pick good n) (some x) / (1 - mass (pick good n) none) =
      1 / (card (Yes good) : ℚ) := by
  have live := ne_of_gt (sub_pos.mpr (failure_strict good n hx budget))
  rw [hit good n hx,div_div,mul_comm (card (Yes good) : ℚ)]
  simpa only [mul_one] using mul_div_mul_left 1 (card (Yes good) : ℚ) live

#print axioms first_eligible
#print axioms partition
#print axioms failure_count
#print axioms no_mass
#print axioms equal_points
#print axioms equal_mass
#print axioms failure
#print axioms failure_strict
#print axioms mass_partition
#print axioms hit
#print axioms conditioned
end
end Chord.Rejection
