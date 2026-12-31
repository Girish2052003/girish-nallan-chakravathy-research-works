import Differential

/-! Exact scope of differential addition. The projective zero pair
    appears for an exceptional difference. The scalar ladder replaces
    the raw result in those cases. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective Chord.Extracted

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {D P Q : XP p} {g h : G}

theorem difference_infinity (zero : D.2 = 0)
    (diff : Rep C D (g-h)) (lp : Rep C P g) (rp : Rep C Q h) :
    addDiff D P Q = (0,0) := by
  have eq := sub_eq_zero.mp (diff.z_zero.mp zero)
  subst h
  rw [addDiff,differential_value,zero,lp.cross rp]
  simp

theorem finite_zero_numerator (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (law : Secants C) (zero : D.1 = 0)
    {x y : ZMod p} (u : Root B (rhs A x)) (v : Root B (rhs A y))
    (diff : Rep C D (C.finite x u - C.finite y v)) : x*y = 1 := by
  by_cases eq : x = y
  · subst y
    have nz := diff.valid.resolve_left (not_not.mpr zero)
    have inv : C.finite x v = -C.finite x u :=
      (C.same_abscissa co x u v).resolve_left (fun ex =>
        nz (diff.z_zero.mpr (sub_eq_zero.mpr ex.symm)))
    rw [inv,sub_neg_eq_add,← two_nsmul] at diff
    exact (sq x).symm.trans ((double_zero_iff two curve co u diff).mp zero)
  · obtain ⟨z,t⟩ := secant_minus law x y u v eq
    rw [← t,rep_finite] at diff
    have vanish := (mul_eq_zero.mp (diff.2.symm.trans zero)).resolve_right diff.1
    have h := secant_product u.property v.property eq
    rw [vanish,mul_zero,zero_mul] at h
    exact sub_eq_zero.mp (sq_eq_zero_iff.mp h)

theorem difference_xzero (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (law : Secants C) (zero : D.1 = 0)
    (diff : Rep C D (g-h)) (lp : Rep C P g) (rp : Rep C Q h) :
    addDiff D P Q = (0,0) := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · subst g
    have lift : Rep C D h := by simpa only [zero_sub,neg_neg] using diff.neg
    rw [addDiff,differential_value,zero,lift.x_zero_of rp zero,(rep_infinity.mp lp).2]
    simp
  rcases affine_or_infinity C h with f|⟨y,v,f⟩
  · subst h
    rw [sub_zero] at diff
    rw [addDiff,differential_value,zero,diff.x_zero_of lp zero,(rep_infinity.mp rp).2]
    simp
  subst g h
  have prod := finite_zero_numerator two curve co law zero u v diff
  rw [rep_finite] at lp rp
  rw [finite_formula D lp.2 rp.2,zero,prod]
  simp

theorem differential_zero_iff (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (law : Secants C)
    (diff : Rep C D (g-h)) (lp : Rep C P g) (rp : Rep C Q h) :
    addDiff D P Q = (0,0) ↔ D.1 = 0 ∨ D.2 = 0 := by
  constructor
  · intro eq
    by_contra miss
    have h := not_or.mp miss
    have ok := (differential_correct two curve co law h.1 h.2 diff lp rp).valid
    simp [eq,alive] at ok
  · rintro (zero|zero)
    · exact difference_xzero two curve co law zero diff lp rp
    · exact difference_infinity zero diff lp rp

theorem differential_live_iff (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (law : Secants C)
    (diff : Rep C D (g-h)) (lp : Rep C P g) (rp : Rep C Q h) :
    alive (addDiff D P Q) ↔ D.1 ≠ 0 ∧ D.2 ≠ 0 := by
  have ok := differential_zero_iff two curve co law diff lp rp
  constructor
  · intro live
    apply not_or.mp
    intro bad
    simp [ok.mpr bad,alive] at live
  · intro h
    exact (differential_correct two curve co law h.1 h.2 diff lp rp).valid

#print axioms difference_infinity
#print axioms finite_zero_numerator
#print axioms difference_xzero
#print axioms differential_zero_iff
#print axioms differential_live_iff
end Chord.Abscissa
