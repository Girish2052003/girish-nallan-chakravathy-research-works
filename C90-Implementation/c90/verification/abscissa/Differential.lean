import Doubling

/-! The differential addition route, with no generic-position
    requirement on the two summands. The difference must have
    nonzero numerator and denominator. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective Chord.Extracted

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {D P Q : XP p} {g h : G}

theorem finite_formula (D : XP p) {x y : ZMod p} (e : P.1 = x*P.2) (f : Q.1 = y*Q.2) :
    addDiff D P Q =
      (4*(D.2*((x*y-1)*P.2*Q.2)^2),4*(D.1*((x-y)*P.2*Q.2)^2)) := by
  rw [addDiff,differential_value,e,f]
  apply Prod.ext <;> dsimp only <;> ring

theorem infinity_left (two : (2 : ZMod p) ≠ 0) (hn : D.1 ≠ 0) (hd : D.2 ≠ 0)
    (diff : Rep C D (0-h)) (lp : Rep C P 0) (rp : Rep C Q h) :
    Rep C (addDiff D P Q) (0+h) := by
  rw [zero_add]
  have lift : Rep C D h := by simpa only [zero_sub,neg_neg] using diff.neg
  rcases affine_or_infinity C h with e|⟨y,v,e⟩
  · exact (hd (lift.z_zero.mpr e)).elim
  rw [e,rep_finite] at rp lift
  rw [rep_infinity] at lp
  rw [e,rep_finite,addDiff,differential_value,lp.2]
  dsimp only
  constructor
  · rw [zero_mul,sub_zero]
    exact mul_ne_zero (four_ne two)
      (mul_ne_zero hn (pow_ne_zero _ (mul_ne_zero lp.1 rp.1)))
  · rw [rp.2,lift.2]
    ring

theorem distinct_sum (two : (2 : ZMod p) ≠ 0) (law : Secants C)
    (hn : D.1 ≠ 0) {x y : ZMod p} (different : x ≠ y)
    (u : Root B (rhs A x)) (v : Root B (rhs A y))
    (diff : Rep C D (C.finite x u - C.finite y v))
    (lp : Rep C P (C.finite x u)) (rp : Rep C Q (C.finite y v)) :
    Rep C (addDiff D P Q) (C.finite x u + C.finite y v) := by
  obtain ⟨z,plus⟩ := law x y u v different
  obtain ⟨w,minus⟩ := secant_minus law x y u v different
  rw [← minus,rep_finite] at diff
  rw [rep_finite] at lp rp
  rw [← plus,rep_finite,finite_formula D lp.2 rp.2]
  dsimp only
  constructor
  · have cut := mul_ne_zero (mul_ne_zero (sub_ne_zero.mpr different) lp.1) rp.1
    exact mul_ne_zero (four_ne two) (mul_ne_zero hn (pow_ne_zero _ cut))
  · rw [mul_pow ((x*y-1)*P.2),mul_pow (x*y-1),secant_product u.property v.property different,
      diff.2]
    ring

/-- Two finite points with equal abscissa and nonidentity difference
    must be inverses, so the sum is infinity. -/
theorem inverse_sum (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (hn : D.1 ≠ 0) (hd : D.2 ≠ 0)
    {x : ZMod p} (u v : Root B (rhs A x))
    (diff : Rep C D (C.finite x u - C.finite x v))
    (lp : Rep C P (C.finite x u)) (rp : Rep C Q (C.finite x v)) :
    Rep C (addDiff D P Q) (C.finite x u + C.finite x v) := by
  have inv : C.finite x v = -C.finite x u :=
    (C.same_abscissa co x u v).resolve_left (fun eq =>
      hd (diff.z_zero.mpr (sub_eq_zero.mpr eq.symm)))
  rw [inv,sub_neg_eq_add,← two_nsmul] at diff
  have safe : x*x ≠ 1 := by
    rw [← sq]
    exact fun eq => hn (exceptional_double two curve co u eq diff)
  rw [rep_finite] at lp rp
  rw [inv,add_neg_cancel,rep_infinity,finite_formula D lp.2 rp.2]
  dsimp only
  have nz := mul_ne_zero (mul_ne_zero (sub_ne_zero.mpr safe) lp.1) rp.1
  exact ⟨mul_ne_zero (four_ne two) (mul_ne_zero hd (pow_ne_zero _ nz)),by simp⟩

theorem differential_correct (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (law : Secants C) (hn : D.1 ≠ 0) (hd : D.2 ≠ 0)
    (diff : Rep C D (g-h)) (lp : Rep C P g) (rp : Rep C Q h) :
    Rep C (addDiff D P Q) (g+h) := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · subst g
    exact infinity_left two hn hd diff lp rp
  rcases affine_or_infinity C h with f|⟨y,v,f⟩
  · subst h
    rw [symm_diff,add_comm]
    have other : Rep C D (0-g) := by rw [← neg_sub]; exact diff.neg
    exact infinity_left two hn hd other rp lp
  subst g h
  by_cases same : x = y
  · subst y
    exact inverse_sum two curve co hn hd u v diff lp rp
  exact distinct_sum two law hn same u v diff lp rp

#print axioms finite_formula
#print axioms infinity_left
#print axioms distinct_sum
#print axioms inverse_sum
#print axioms differential_correct
end Chord.Abscissa
