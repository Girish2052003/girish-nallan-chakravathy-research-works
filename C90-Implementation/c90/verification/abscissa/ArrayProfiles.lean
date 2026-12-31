import ArrayValidator

/-! Final statements for all three prime and degree lists. They cover
    either supported limb width through the existing FieldCtx model. -/
namespace Chord.Abscissa.Array
open Chord.C90.ZWords Chord.Affine Chord.Certificates Chord.Validation

variable {qs : List ℕ}

def Sizes (qs : List ℕ) :=
  0 < qs.length ∧ qs.length ≤ 131 ∧ qs.all (fun q => decide (q < 2^16)) = true

set_option maxRecDepth 8192 in
theorem sizes : Sizes factors128 ∧ Sizes factors192 ∧ Sizes factors256 := by
  unfold Sizes
  decide +kernel

theorem factors {h : ℕ} (c : FieldCtx h) (e : 2*h+1=modulus qs)
    (ready : Ready qs) (small : Sizes qs) : Factors c qs := by
  refine ⟨ready.1,?_,by rw [e]; exact ready.2.2.1.1⟩
  intro q hq
  have fits := of_decide_eq_true (List.all_eq_true.mp small.2.2 q hq)
  have size : 2^16 ≤ c.B := by
    rcases c.spec.layout.1 with h|h
    · exact le_of_eq h.1.symm
    · rw [h.1]; decide
  exact ⟨lt_of_lt_of_le (by decide : 0 < 2) (ready.1.2 q hq).1.1,lt_of_lt_of_le fits size⟩

/-- The order criterion is specific to the supplied modulus and prime
    list. For inputs outside the accepted field range, the right side
    is false irrespective of the residue's order. -/
def Statement (qs : List ℕ) (prime : (modulus qs).Prime) : Prop :=
  ∀ {h : ℕ} (e : 2*h+1=modulus qs),
  letI : Fact (2*h+1).Prime := ⟨e.symm ▸ prime⟩
  ∀ {c : FieldCtx h} (k : Constants c) {xs : Digits} {a : ℕ} {x : R h},
    Chord.C90.ZWords.Words c xs a → decode c a = x →
    ∀ {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
      (C : Admissible x → Chart x 1 G) (W : Admissible x → Chart x (-1) T),
      (∀ adm, Secants (C adm)) → (∀ adm, Secants (W adm)) →
      (Admissible x → Gap (Fintype.card G) (2*h+1+1) * Gap (Fintype.card G) (2*h+1+1)
        ≤ 4*(2*h+1)) →
      (valid k qs xs = true ↔ a < 2*h+1 ∧ Admissible x ∧
        Fintype.card G = 2*h+1+1 ∧ Fintype.card T = 2*h+1+1)

structure Certified (qs : List ℕ) : Prop where
  prime : (modulus qs).Prime
  numeric : Ready qs
  size : Sizes qs
  result : Statement qs prime

theorem instantiate (ready : Chord.Affine.Verified qs) (small : Sizes qs) : Certified qs := by
  refine ⟨ready.prime,ready.numeric,small,?_⟩
  intro h e
  haveI : Fact (2*h+1).Prime := ⟨e.symm ▸ ready.prime⟩
  intro c k xs a x wx eq G T _ _ _ _ C W left right hasse
  have cap : 4*(2*h+1) < qs.prod*qs.prod := by rw [e]; exact ready.numeric.2.2.2
  have valid := valid_iff k (factors c e ready.numeric small) cap wx eq C W left right hasse
  simpa only [small.1,small.2.1,true_and] using valid

theorem profile128 : Certified factors128 := instantiate Chord.Affine.profile128 sizes.1
theorem profile192 : Certified factors192 := instantiate Chord.Affine.profile192 sizes.2.1
theorem profile256 : Certified factors256 := instantiate Chord.Affine.profile256 sizes.2.2

#print axioms sizes
#print axioms factors
#print axioms instantiate
#print axioms profile128
#print axioms profile192
#print axioms profile256
end Chord.Abscissa.Array
