import Chord

/-! The quotient and the linear-coordinate statement in section 2 of
    CHORD_PROOFS.md. These statements concern all formal field pairs. -/
namespace Chord.Coordinates
variable {h : ℕ}

def identified (h : ℕ) : Setoid (Pair h) where
  r := orbit
  iseqv := by
    refine ⟨fun x => Or.inl rfl,?_,?_⟩
    · intro x y e
      exact (T3 y x).mp ((T3 x y).mpr e).symm
    · intro x y z e f
      exact (T3 x z).mp (((T3 x y).mpr e).trans ((T3 y z).mpr f))

def labels (h : ℕ) : Quotient (identified h) → Msg h :=
  Quotient.lift chord (fun x y e => (T3 x y).mpr e)

theorem bijection (h : ℕ) : Function.Bijective (labels h) := by
  constructor
  · intro p q
    refine Quotient.inductionOn₂ p q ?_
    intro x y eq
    exact Quotient.sound ((T3 x y).mp eq)
  · intro m
    obtain ⟨p,hp⟩ := T3_onto m
    exact ⟨Quotient.mk (identified h) p,hp⟩

theorem single_negation (u v : R h) :
    chord (u,-v) = ((chord (u,v)).2,(chord (u,v)).1) := by
  simp only [chord,mid,sub_neg_eq_add,← sub_eq_add_neg]

def row (c d x y : R h) := fold (c*x+d*y)

theorem row_invariance (c d : R h) :
    (∀ x y, row c d x y = row c d y x) ↔ d=c ∨ d= -c := by
  constructor
  · intro inv
    have eq := inv 0 1
    simp only [row,mul_zero,mul_one,zero_add,add_zero] at eq
    exact (T1 d c).mp eq
  · rintro (rfl|rfl) x y
    · exact congrArg fold (add_comm _ _)
    · apply (T1 _ _).mpr
      right
      ring

def invariant (c d e f : R h) :=
  ∀ x y, (row c d x y,row e f x y) = (row c d y x,row e f y x)

/-- Nonzero determinant suffices here. An inverse is not needed for
    the implication. In a field the two conditions are equivalent. -/
theorem classification (c d e f : R h) (det : c*f-d*e ≠ 0) :
    invariant c d e f ↔
      c ≠ 0 ∧ e ≠ 0 ∧ ((d=c ∧ f= -e) ∨ (d= -c ∧ f=e)) := by
  constructor
  · intro inv
    have r := (row_invariance c d).mp (fun x y => congrArg Prod.fst (inv x y))
    have s := (row_invariance e f).mp (fun x y => congrArg Prod.snd (inv x y))
    refine ⟨?_,?_,?_⟩
    · intro z
      apply det
      rcases r with r|r <;> rw [r,z] <;> ring
    · intro z
      apply det
      rcases s with s|s <;> rw [s,z] <;> ring
    · rcases r with r|r <;> rcases s with s|s
      · exact (det (by rw [r,s]; ring)).elim
      · exact Or.inl ⟨r,s⟩
      · exact Or.inr ⟨r,s⟩
      · exact (det (by rw [r,s]; ring)).elim
  · rintro ⟨_,_,alts⟩ x y
    rcases alts with ⟨r,s⟩|⟨r,s⟩
    · exact Prod.ext ((row_invariance c d).mpr (Or.inl r) x y)
        ((row_invariance e f).mpr (Or.inr s) x y)
    · exact Prod.ext ((row_invariance c d).mpr (Or.inr r) x y)
        ((row_invariance e f).mpr (Or.inl s) x y)

#print axioms bijection
#print axioms single_negation
#print axioms row_invariance
#print axioms classification
end Chord.Coordinates
