import Bridge
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Algebra.Order.Field.Basic
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Data.Fintype.Vector
import Mathlib.Data.Fintype.Pi
import Mathlib.Tactic.Ring

/-! Exact rational probabilities on finite uniform inputs. Every
    application interpreting a ratio as a probability has nonzero
    sample-space size. No numerical approximations enter these laws. -/
namespace Chord.Counting
open Fintype
open scoped Classical
noncomputable section

variable {Ω Ψ Y Z : Type} [Fintype Ω] [Fintype Ψ]

abbrev Fiber {A B : Type} (f : A → B) (y : B) := {u // f u = y}

def points (f : Ω → Y) (y : Y) : ℕ := card (Fiber f y)
def mass (f : Ω → Y) (y : Y) : ℚ := points f y / (card Ω : ℚ)

theorem weight_pos (A : Type) [Fintype A] [Nonempty A] : (0 : ℚ) < card A :=
  Nat.cast_pos.mpr Fintype.card_pos

theorem count_via (f : Ω → Y) (y : Y) (e : Fiber f y ≃ Ψ) : points f y = card Ψ :=
  Fintype.card_congr e

theorem points_transport {T : Type} (f : Ω → Y) (y : Y) (g : Ψ → T) (t : T)
    (e : Fiber f y ≃ Fiber g t) : points f y = points g t :=
  Fintype.card_congr e

theorem count_bound (f : Ω → Y) (y : Y) (k : Fiber f y → Ψ) (inj : Function.Injective k) :
    points f y ≤ card Ψ :=
  Fintype.card_le_of_injective k inj

theorem points_le (f : Ω → Y) (y : Y) : points f y ≤ card Ω :=
  Fintype.card_subtype_le _

theorem mass_range [Nonempty Ω] (f : Ω → Y) (y : Y) : 0 ≤ mass f y ∧ mass f y ≤ 1 := by
  constructor
  · exact div_nonneg (Nat.cast_nonneg _) (Nat.cast_nonneg _)
  · exact (div_le_one (weight_pos Ω)).mpr (Nat.cast_le.mpr (points_le f y))

theorem mass_zero (f : Ω → Y) (y : Y) (miss : ∀ u, f u ≠ y) : mass f y = 0 := by
  have empty : IsEmpty (Fiber f y) := ⟨fun u => miss u.1 u.2⟩
  simp only [mass,points,Fintype.card_eq_zero,Nat.cast_zero,zero_div]

theorem mass_le_ratio [Nonempty Ω] (f : Ω → Y) (y : Y) {numerator denominator : ℕ}
    (pos : 0 < denominator) (bound : points f y * denominator ≤ numerator * card Ω) :
    mass f y ≤ (numerator : ℚ) / denominator := by
  apply (div_le_div_iff₀ (weight_pos Ω) (Nat.cast_pos.mpr pos)).mpr
  rw [← Nat.cast_mul,← Nat.cast_mul]
  exact Nat.cast_le.mpr bound

theorem mass_reindex (f : Ω → Y) (e : Ψ ≃ Ω) (y : Y) :
    mass (fun v => f (e v)) y = mass f y := by
  have c : points (fun v => f (e v)) y = points f y :=
    Fintype.card_congr (Equiv.subtypeEquiv e (fun _ => Iff.rfl))
  rw [mass,c,Fintype.card_congr e,mass]

theorem mass_congr (f g : Ω → Y) (eq : ∀ u, f u = g u) (y : Y) : mass f y = mass g y := by
  rw [funext eq]

theorem points_bijective (f : Ω → Y) (bij : Function.Bijective f) (y : Y) :
    points f y = 1 := by
  obtain ⟨a,ha⟩ := bij.2 y
  let e : Fiber f y ≃ Unit := {
    toFun := fun _ => ()
    invFun := fun _ => ⟨a,ha⟩
    left_inv := fun u => Subtype.ext (bij.1 (ha.trans u.2.symm))
    right_inv := fun _ => rfl }
  exact (Fintype.card_congr e).trans Fintype.card_unique

theorem mass_bijective (f : Ω → Y) (bij : Function.Bijective f) (y : Y) :
    mass f y = 1 / (card Ω : ℚ) := by
  rw [mass,points_bijective _ bij,Nat.cast_one]

theorem mass_product (f : Ω → Y) (g : Ψ → Z) (y : Y) (z : Z) :
    mass (fun p : Ω × Ψ => (f p.1,g p.2)) (y,z) = mass f y * mass g z := by
  let e : Fiber (fun p : Ω × Ψ => (f p.1,g p.2)) (y,z) ≃ Fiber f y × Fiber g z := {
    toFun := fun u => (⟨u.1.1, congrArg Prod.fst u.2⟩,⟨u.1.2, congrArg Prod.snd u.2⟩)
    invFun := fun t => ⟨(t.1.1,t.2.1),Prod.ext t.1.2 t.2.2⟩
    left_inv := fun _ => rfl
    right_inv := fun _ => rfl }
  have h : points (fun p : Ω × Ψ => (f p.1,g p.2)) (y,z) = points f y * points g z := by
    rw [count_via _ _ e,card_prod]
    rfl
  unfold mass
  rw [h,card_prod,Nat.cast_mul,Nat.cast_mul,div_mul_div_comm]

theorem mass_project [Nonempty Ψ] (f : Ω → Y) (y : Y) :
    mass (fun t : Ω × Ψ => f t.1) y = mass f y := by
  let e : Fiber (fun t : Ω × Ψ => f t.1) y ≃ Fiber f y × Ψ := {
    toFun := fun u => (⟨u.1.1,u.2⟩,u.1.2)
    invFun := fun t => ⟨(t.1.1,t.2),t.1.2⟩
    left_inv := fun _ => rfl
    right_inv := fun _ => rfl }
  unfold mass points
  rw [card_congr e,card_prod,card_prod,Nat.cast_mul,Nat.cast_mul,← div_mul_div_comm,
    div_self (ne_of_gt (weight_pos Ψ)),mul_one]

/-- Every sample is counted exactly once, in the fiber of its output. -/
theorem total_count [Fintype Y] (f : Ω → Y) : (∑ y, points f y) = card Ω := by
  let e : (Σ y, Fiber f y) ≃ Ω := {
    toFun := fun t => t.2.1
    invFun := fun u => ⟨f u,u,rfl⟩
    left_inv := by
      rintro ⟨_,u,rfl⟩
      rfl
    right_inv := fun _ => rfl }
  exact (Fintype.card_sigma.symm.trans (Fintype.card_congr e))

theorem total_mass [Fintype Y] [Nonempty Ω] (f : Ω → Y) : (∑ y, mass f y) = 1 := by
  simp only [mass,div_eq_mul_inv]
  rw [← Finset.sum_mul,← Nat.cast_sum,total_count,mul_inv_cancel₀ (ne_of_gt (weight_pos Ω))]

theorem vector_card (A : Type) [Fintype A] (n : ℕ) :
    Fintype.card (List.Vector A n) = Fintype.card A ^ n := by
  rw [card_congr (Equiv.vectorEquivFin A n),card_fun,card_fin]

#print axioms weight_pos
#print axioms count_via
#print axioms points_transport
#print axioms count_bound
#print axioms points_le
#print axioms mass_range
#print axioms mass_zero
#print axioms mass_le_ratio
#print axioms mass_reindex
#print axioms mass_congr
#print axioms points_bijective
#print axioms mass_bijective
#print axioms mass_product
#print axioms mass_project
#print axioms total_count
#print axioms total_mass
#print axioms vector_card
end
end Chord.Counting
