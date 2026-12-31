import Tapes

/-! Uniform finite functions. All addresses below are elements of
    finite sets. No implementation of a hash function is assumed. -/
namespace Chord.IdealTable
open Fintype Chord.Counting Chord.Tapes
open scoped Classical
noncomputable section

variable {I U V W Y : Type}

/-- Explicit bijection splitting a whole random function at an address. -/
def takeOne [DecidableEq I] (i : I) (V : Type) :
    (I → V) ≃ V × ({j // j ≠ i} → V) where
  toFun := fun f => (f i,fun j => f j.1)
  invFun := fun t j => if e : j = i then t.1 else t.2 ⟨j,e⟩
  left_inv := by
    intro f
    funext j
    dsimp only
    split
    · rename_i h
      rw [h]
    · rfl
  right_inv := by
    intro v
    apply Prod.ext
    · simp
    · funext j
      simp [j.property]

def restrictTable (P : I → Prop) [DecidablePred P] (V : Type) :
    (I → V) ≃ ({i // P i} → V) × ({i // ¬P i} → V) where
  toFun := fun f => (fun i => f i.1,fun j => f j.1)
  invFun := fun t i => if e : P i then t.1 ⟨i,e⟩ else t.2 ⟨i,e⟩
  left_inv := by intro f; funext i; dsimp only; split <;> rfl
  right_inv := by
    intro t
    apply Prod.ext <;> funext i <;> simp [i.property]

def two [DecidableEq I] {i j : I} (ne : j ≠ i) (V : Type) :
    (I → V) ≃ (V × V) × ({a : {u // u ≠ i} // a ≠ ⟨j,ne⟩} → V) :=
  (takeOne i V).trans ((Equiv.prodCongr (Equiv.refl _) (takeOne ⟨j,ne⟩ V)).trans
    (Equiv.prodAssoc _ _ _).symm)

def tablePair (I : Type) (e : U ≃ V × W) :
    (I → U) ≃ (I → V) × (I → W) :=
  (Equiv.arrowCongr (Equiv.refl _) e).trans
    (Equiv.arrowProdEquivProdArrow I (fun _ => V) (fun _ => W))

variable [Fintype I] [DecidableEq I] [Fintype V] [Nonempty V]

theorem fixed_law (i : I) (f : V → Y) (y : Y) :
    mass (fun t : I → V => f (t i)) y = mass f y :=
  trim_preserves (takeOne i V) f y

theorem fixed_uniform (i : I) (v : V) :
    mass (fun t : I → V => t i) v = 1 / (card V : ℚ) :=
  (fixed_law i id v).trans (mass_bijective _ Function.bijective_id v)

theorem two_uniform {i j : I} (ne : j ≠ i) (v w : V) :
    mass (fun t : I → V => (t i,t j)) (v,w) = 1 / (card V : ℚ) * (1 / (card V : ℚ)) := by
  have t := (trim_preserves (two ne V) id (v,w)).trans
    (mass_bijective _ Function.bijective_id _)
  rw [card_prod,Nat.cast_mul] at t
  rw [div_mul_div_comm,one_mul]
  exact t

theorem subset_uniform (P : I → Prop) [DecidablePred P] (v : {i // P i} → V) :
    mass (fun t : I → V => fun i : {j // P j} => t i.1) v =
    1 / (card V : ℚ) ^ card {i // P i} := by
  have t := (trim_preserves (restrictTable P V) id v).trans
    (mass_bijective _ Function.bijective_id _)
  rw [card_fun,Nat.cast_pow] at t
  exact t

omit [Nonempty V] in
theorem independent_slices (P : I → Prop) [DecidablePred P]
    (v : {i // P i} → V) (w : {i // ¬P i} → V) :
    mass (fun t : I → V => ((fun i : {j // P j} => t i.1),(fun i : {j // ¬P j} => t i.1))) (v,w)
      = 1 / (card V : ℚ)^card {i // P i} * (1 / (card V : ℚ)^card {i // ¬P i}) := by
  have t := mass_bijective _ (restrictTable P V).bijective (v,w)
  rw [card_congr (restrictTable P V),card_prod,card_fun,card_fun,Nat.cast_mul,
    Nat.cast_pow,Nat.cast_pow] at t
  rw [div_mul_div_comm,one_mul]
  exact t

omit [Nonempty V] in
theorem trim_table [Fintype U] [Fintype W] [Nonempty W] (e : U ≃ V × W)
    (f : (I → V) → Y) (y : Y) :
    mass (fun t : I → U => f (fun i => (e (t i)).1)) y = mass f y :=
  trim_preserves (tablePair I e) f y

theorem two_tables [Fintype W] [Nonempty W] (i j : I) (v : V) (w : W) :
    mass (fun t : (I → V) × (I → W) => (t.1 i,t.2 j)) (v,w) =
      1 / (card V : ℚ) * (1 / (card W : ℚ)) := by
  have t := mass_product (fun x : I → V => x i) (fun x : I → W => x j) v w
  rw [fixed_uniform,fixed_uniform] at t
  exact t

#print axioms fixed_law
#print axioms fixed_uniform
#print axioms two_uniform
#print axioms subset_uniform
#print axioms independent_slices
#print axioms trim_table
#print axioms two_tables
end
end Chord.IdealTable
