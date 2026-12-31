import Relation

namespace Chord.Projective
open Chord.Extracted
variable {K : Type} [Field K] {a n d : K}

theorem four_ne (two : (2 : K) ≠ 0) : (4 : K) ≠ 0 := by
  rw [show (4:K) = 2*2 by ring]
  exact mul_ne_zero two two

theorem dbl_alive (two : (2 : K) ≠ 0) (curve : regular a) (h : ratio a n d)
    {P : Point K} (pt : alive P) : alive (dbl n d P) := by
  obtain ⟨x,z⟩ := P
  simp only [alive] at pt
  rw [dbl,twice_value _ _ _ _ _ h.2]
  simp only [alive]
  by_cases e : x^2 = z^2
  · have nz : z ≠ 0 := by
      intro ez
      rw [ez,zero_pow (by decide : 2 ≠ 0)] at e
      exact pow_ne_zero 2 (pt.resolve_right (not_not.mpr ez)) e
    have nx : x ≠ 0 := by
      intro k
      rw [k,zero_pow (by decide : 2 ≠ 0)] at e
      exact pow_ne_zero 2 nz e.symm
    right
    refine mul_ne_zero (mul_ne_zero (mul_ne_zero (mul_ne_zero (four_ne two) h.1) nx) nz) ?_
    rcases sq_eq_sq_iff_eq_or_eq_neg.mp e with eq | eq
    · rw [eq,show z^2 + a*z*z + z^2 = (a+2)*z^2 by ring]
      exact mul_ne_zero curve.1 (pow_ne_zero _ nz)
    · rw [eq,show (-z)^2 + a * -z * z + z^2 = -(a-2)*z^2 by ring]
      exact mul_ne_zero (neg_ne_zero.mpr curve.2) (pow_ne_zero _ nz)
  · exact Or.inl (mul_ne_zero h.1 (pow_ne_zero _ (sub_ne_zero.mpr e)))

/-- A zero numerator and denominator would force the same exceptional
    abscissa in both registers, contradicting the biquadratic relation. -/
theorem diff_alive (two : (2 : K) ≠ 0) (curve : regular a)
    {s t x z y w : K} (hs : s ≠ 0) (ht : t ≠ 0)
    (lp : alive (x,z)) (rp : alive (y,w))
    (rel : relation a (s,t) (x,z) (y,w) = 0) :
    alive (addDiff (s,t) (x,z) (y,w)) := by
  rw [addDiff,differential_value]
  simp only [alive] at lp rp ⊢
  by_cases g : x*y-z*w = 0
  case neg => exact Or.inl (mul_ne_zero (four_ne two) (mul_ne_zero ht (pow_ne_zero _ g)))
  by_cases f : x*w-z*y = 0
  case neg => exact Or.inr (mul_ne_zero (four_ne two) (mul_ne_zero hs (pow_ne_zero _ f)))
  exfalso
  have sq : x^2 = z^2 := by
    apply sub_eq_zero.mp
    rcases rp with hy | hw
    · apply (mul_eq_zero.mp (show (x^2-z^2)*y = 0 by
        rw [show (x^2-z^2)*y = x*(x*y-z*w)+z*(x*w-z*y) by ring,g,f]; ring)).resolve_right hy
    · apply (mul_eq_zero.mp (show (x^2-z^2)*w = 0 by
        rw [show (x^2-z^2)*w = x*(x*w-z*y)+z*(x*y-z*w) by ring,g,f]; ring)).resolve_right hw
  have nz : z ≠ 0 := by
    intro ez
    rw [ez,zero_pow (by decide : 2 ≠ 0)] at sq
    exact pow_ne_zero 2 (lp.resolve_right (not_not.mpr ez)) sq
  have no : (x*y+z*w)*(x*w+z*y)+2*a*x*z*y*w ≠ 0 := by
    rcases sq_eq_sq_iff_eq_or_eq_neg.mp sq with eq | eq
    · subst x
      have hw : w = y := mul_left_cancel₀ nz (sub_eq_zero.mp f)
      subst w
      have hy : y ≠ 0 := rp.elim id id
      rw [show (z*y+z*y)*(z*y+z*y)+2*a*z*z*y*y = 2*(a+2)*z^2*y^2 by ring]
      exact mul_ne_zero (mul_ne_zero (mul_ne_zero two curve.1) (pow_ne_zero _ nz)) (pow_ne_zero _ hy)
    · subst x
      have hw : w = -y := mul_left_cancel₀ nz (by
        rw [mul_neg, ← neg_mul, sub_eq_zero.mp g])
      subst w
      have hy : y ≠ 0 := by simpa using rp
      rw [show (-z*y+z* -y)*(-z* -y+z*y)+2*a* -z*z*y* -y = 2*(a-2)*z^2*y^2 by ring]
      exact mul_ne_zero (mul_ne_zero (mul_ne_zero two curve.2) (pow_ne_zero _ nz)) (pow_ne_zero _ hy)
  simp only [relation,g,f,zero_pow (by decide : 2 ≠ 0),zero_mul,zero_add,zero_sub,neg_eq_zero] at rel
  exact mul_ne_zero (mul_ne_zero (mul_ne_zero two hs) ht) no rel

#print axioms dbl_alive
#print axioms diff_alive
end Chord.Projective
