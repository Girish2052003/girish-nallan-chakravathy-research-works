import Tangent

/-! Tangent and secant identities on B*y² = x³ + A*x² + x.
    We assume the affine secant law, to complement the tangent and
    inversion laws in Chart. Only the resulting abscissa is required. -/
namespace Chord.Abscissa
open Chord.Affine

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G : Type} [AddCommGroup G]

def sec (A B x u y v : ZMod p) :=
  B*((u-v)/(x-y))^2 - A - x - y

def Secants (C : Chart A B G) : Prop :=
  ∀ (x y : ZMod p) (u : Root B (rhs A x)) (v : Root B (rhs A y)), x ≠ y →
    ∃ z : Root B (rhs A (sec A B x u.val y v.val)),
      C.finite (sec A B x u.val y v.val) z = C.finite x u + C.finite y v

theorem secant_minus {C : Chart A B G} (law : Secants C)
    (x y : ZMod p) (u : Root B (rhs A x)) (v : Root B (rhs A y)) (different : x ≠ y) :
    ∃ z : Root B (rhs A (sec A B x u.val y (-v.val))),
      C.finite (sec A B x u.val y (-v.val)) z = C.finite x u - C.finite y v := by
  obtain ⟨z,eq⟩ := law x y u (opposite v) different
  have inv : C.finite y (opposite v) = -C.finite y v := C.inversion y v
  rw [inv,← sub_eq_add_neg] at eq
  exact ⟨z,eq⟩

theorem tangent_identity (two : (2 : ZMod p) ≠ 0) (co : B ≠ 0)
    {x u : ZMod p} (on_curve : B*u^2 = rhs A x) (nz : u ≠ 0) :
    4 * rhs A x * doubleX A B x u = (x^2-1)^2 := by
  have den := mul_ne_zero (mul_ne_zero two co) nz
  have clear : slope A B x u * (2*B*u) = 3*x^2+2*A*x+1 :=
    div_mul_cancel₀ _ den
  calc
    _ = (slope A B x u * (2*B*u))^2 - 4*rhs A x*(A+2*x) := by
      rw [← on_curve,doubleX]
      ring
    _ = _ := by rw [clear,rhs]; ring

/-- A common numerator for the two secants, useful even when one
    of the ordinates is zero. -/
def middle (A x y : ZMod p) := (x*y+1)*(x+y)+2*A*x*y

theorem secant_identity {x u y v : ZMod p}
    (hu : B*u^2 = rhs A x) (hv : B*v^2 = rhs A y) (different : x ≠ y) :
    sec A B x u y v * (x-y)^2 = middle A x y - 2*B*u*v := by
  have clear : (u-v)/(x-y)*(x-y) = u-v := div_mul_cancel₀ _ (sub_ne_zero.mpr different)
  calc
    _ = B*((u-v)/(x-y)*(x-y))^2 - (A+x+y)*(x-y)^2 := by unfold sec; ring
    _ = B*u^2 + B*v^2 - (A+x+y)*(x-y)^2 - 2*B*u*v := by rw [clear]; ring
    _ = _ := by rw [hu,hv,rhs,rhs,middle]; ring

theorem secant_product {x u y v : ZMod p}
    (hu : B*u^2 = rhs A x) (hv : B*v^2 = rhs A y) (different : x ≠ y) :
    (x*y-1)^2 = sec A B x u y v * sec A B x u y (-v) * (x-y)^2 := by
  have hn : B*(-v)^2 = rhs A y := by rw [neg_sq,hv]
  apply mul_right_cancel₀ (pow_ne_zero 2 (sub_ne_zero.mpr different))
  calc
    _ = (middle A x y)^2 - 4*rhs A x*rhs A y := by unfold middle rhs; ring
    _ = (middle A x y - 2*B*u*v)*(middle A x y - 2*B*u*(-v)) := by
      rw [← hu,← hv]
      ring
    _ = _ := by rw [← secant_identity hu hv different,← secant_identity hu hn different]; ring

#print axioms secant_minus
#print axioms tangent_identity
#print axioms secant_identity
#print axioms secant_product
end Chord.Abscissa
