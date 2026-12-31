import Representation

/-! Correctness of the projective doubling formula at arbitrary scale. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective Chord.Extracted

variable {p : ℕ} [Fact p.Prime] {A B n d : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {P Q : XP p} {g : G}

theorem standard_ratio (two : (2 : ZMod p) ≠ 0) (A : ZMod p) :
    ratio A ((A+2)/4) 1 :=
  ⟨one_ne_zero,by rw [mul_one,mul_div_cancel₀ _ (four_ne two)]⟩

theorem start_ratio {h : ℕ} [Fact (2*h+1).Prime] (a : R h) :
    ratio a (start_curve a).1 (start_curve a).2 :=
  ⟨one_ne_zero,start_value a⟩

theorem dbl_finite_formula (h : ratio A n d) {x : ZMod p} (eq : P.1 = x*P.2) :
    dbl n d P =
      (d*P.2^4*(x^2-1)^2, d*P.2^4*(4*rhs A x)) := by
  rw [dbl,twice_value _ _ _ _ _ h.2,eq,rhs]
  apply Prod.ext <;> dsimp only <;> ring

theorem dbl_infinite_formula (h : ratio A n d) (eq : P.2 = 0) :
    dbl n d P = (d*P.1^4,0) := by
  rw [dbl,twice_value _ _ _ _ _ h.2,eq]
  apply Prod.ext <;> dsimp only <;> ring

/-- This includes infinity, every point of order two and points
    whose doubles have abscissa zero. -/
theorem doubling (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) (h : ratio A n d) (hP : Rep C P g) :
    Rep C (dbl n d P) ((2:ℕ) • g) := by
  have live := dbl_alive two curve h hP.valid
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · rw [e,smul_zero]
    exact ⟨live,by rw [if_pos rfl,dbl_infinite_formula h (hP.z_zero.mpr e)]⟩
  · rw [e,rep_finite] at hP
    rw [e]
    by_cases zero : u.val = 0
    · rw [C.double_zero_y x u zero]
      have f : rhs A x = 0 := u.property.symm.trans (by simp [zero])
      refine ⟨live,?_⟩
      rw [if_pos rfl,dbl_finite_formula h hP.2]
      simp only [f,mul_zero]
    · obtain ⟨z,t⟩ := C.tangent x u zero
      have eq : C.finite (doubleX A B x u.val) z = (2:ℕ) • C.finite x u := t
      have nz : rhs A x ≠ 0 := u.property ▸ (mul_ne_zero co (pow_ne_zero _ zero))
      rw [← eq,rep_finite,dbl_finite_formula h hP.2]
      refine ⟨mul_ne_zero (mul_ne_zero h.1 (pow_ne_zero _ hP.1))
        (mul_ne_zero (four_ne two) nz),?_⟩
      dsimp only
      rw [← tangent_identity two co u.property zero]
      ring

/-- If a finite representative has abscissa ±1, then the numerator
    of every representative of the double vanishes. -/
theorem exceptional_double (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) {x : ZMod p} (u : Root B (rhs A x)) (unit : x^2 = 1)
    (hQ : Rep C Q ((2:ℕ) • C.finite x u)) : Q.1 = 0 := by
  have std := standard_ratio two A
  have rep := doubling two curve co std (unit_affine C x u)
  apply rep.x_zero_of hQ
  rw [dbl_finite_formula std (show (x,(1:ZMod p)).1 = x*(x,(1:ZMod p)).2 by simp)]
  simp [unit]

theorem double_zero_iff (two : (2 : ZMod p) ≠ 0) (curve : regular A)
    (co : B ≠ 0) {x : ZMod p} (u : Root B (rhs A x))
    (hQ : Rep C Q ((2:ℕ) • C.finite x u)) : Q.1 = 0 ↔ x^2 = 1 := by
  refine ⟨?_,fun eq => exceptional_double two curve co u eq hQ⟩
  intro zero
  have std := standard_ratio two A
  have rep := doubling two curve co std (unit_affine C x u)
  have e := hQ.x_zero_of rep zero
  rw [dbl_finite_formula std (show (x,(1:ZMod p)).1 = x*(x,(1:ZMod p)).2 by simp)] at e
  simpa only [one_pow,one_mul,sq_eq_zero_iff,sub_eq_zero] using e

#print axioms double_zero_iff
#print axioms standard_ratio
#print axioms start_ratio
#print axioms dbl_finite_formula
#print axioms dbl_infinite_formula
#print axioms doubling
#print axioms exceptional_double
end Chord.Abscissa
