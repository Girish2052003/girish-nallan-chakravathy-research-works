import RationalFibers

/-! The two omitted abscissae and the point at infinity. We use
    ordinary affine inversion and the tangent formula for B*y²=f(x).
    The group and these two laws are explicit inputs to the model. -/
namespace Chord.Affine
noncomputable section

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}

def slope (A B x y : ZMod p) := (3*x^2+2*A*x+1)/(2*B*y)
def doubleX (A B x y : ZMod p) := B*(slope A B x y)^2 - A - 2*x

/-- At x = 1, the tangent slope equals y for every nonvertical
    tangent. This calculation works for both choices of B. -/
theorem slope_one (shape : p%4 = 3) (nz : B ≠ 0)
    (a : Root B (rhs A 1)) (ay : a.val ≠ 0) : slope A B 1 a.val = a.val := by
  apply (div_eq_iff (mul_ne_zero (mul_ne_zero (two_ne shape) nz) ay)).mpr
  calc
    _ = 2*rhs A 1 := by unfold rhs; ring
    _ = 2*(B*a.val^2) := congrArg (fun z => 2*z) a.property.symm
    _ = _ := by ring

theorem double_one (shape : p%4 = 3) (nz : B ≠ 0)
    (a : Root B (rhs A 1)) (ay : a.val ≠ 0) : doubleX A B 1 a.val = 0 := by
  rw [doubleX,slope_one shape nz a ay,a.property,rhs]
  ring

/-- A chart describes all points, one at infinity plus the affine
    solutions. The tangent assumption concerns only the abscissa.
    The second coordinate need not be computed by the validator. -/
structure Chart (A B : ZMod p) (G : Type) [AddCommGroup G] where
  ofPoint : Point A B ≃ G
  infinity : ofPoint none = 0
  inversion : ∀ (x : ZMod p) (y : Root B (rhs A x)),
    ofPoint (some ⟨x,opposite y⟩) = -ofPoint (some ⟨x,y⟩)
  tangent : ∀ (x : ZMod p) (y : Root B (rhs A x)), y.val ≠ 0 →
    ∃ z : Root B (rhs A (doubleX A B x y.val)),
      ofPoint (some ⟨doubleX A B x y.val,z⟩) = (2:ℕ) • ofPoint (some ⟨x,y⟩)

namespace Chart
variable {G : Type} [AddCommGroup G] (C : Chart A B G)

def finite (x : ZMod p) (y : Root B (rhs A x)) := C.ofPoint (some ⟨x,y⟩)

def coord (g : G) : ℕ :=
  match C.ofPoint.symm g with
  | none => 0
  | some pt => pt.fst.val

theorem coord_infinity : C.coord 0 = 0 := by
  rw [← C.infinity,coord,Equiv.symm_apply_apply]

theorem coord_finite (x : ZMod p) (y : Root B (rhs A x)) :
    C.coord (C.finite x y) = x.val := by
  rw [coord,finite,Equiv.symm_apply_apply]

theorem range (g : G) : C.coord g < p := by
  unfold coord
  cases C.ofPoint.symm g with
  | none => exact (Fact.out : p.Prime).pos
  | some a => exact ZMod.val_lt a.fst

theorem nonidentity (x : ZMod p) (y : Root B (rhs A x)) : C.finite x y ≠ 0 := by
  intro eq
  have t := C.ofPoint.injective (eq.trans C.infinity.symm)
  exact Option.noConfusion t

theorem same_abscissa (nz : B ≠ 0) (x : ZMod p) (y z : Root B (rhs A x)) :
    C.finite x z = C.finite x y ∨ C.finite x z = -C.finite x y := by
  rcases same_sign nz z y with e|e
  · exact Or.inl (congrArg (C.finite x) (Subtype.ext e))
  · exact Or.inr ((congrArg (C.finite x) (show z = opposite y from Subtype.ext e)).trans
      (C.inversion x y))

theorem double_zero_y (x : ZMod p) (y : Root B (rhs A x)) (zero : y.val = 0) :
    (2:ℕ) • C.finite x y = 0 := by
  have same : opposite y = y := Subtype.ext (by change -y.val = y.val; rw [zero,neg_zero])
  have neg := C.inversion x y
  rw [same] at neg
  rw [two_nsmul]
  exact neg_eq_iff_add_eq_zero.mp neg.symm

theorem double_zero_x (nz : B ≠ 0) (x : ZMod p) (y : Root B (rhs A x)) (zero : x = 0) :
    (2:ℕ) • C.finite x y = 0 := by
  apply C.double_zero_y
  have e := y.property
  have t : B*y.val^2 = 0 := e.trans (by simp [rhs,zero])
  exact sq_eq_zero_iff.mp ((mul_eq_zero.mp t).resolve_left nz)

theorem four_one (shape : p%4 = 3) (nz : B ≠ 0) (y : Root B (rhs A 1)) :
    (4:ℕ) • C.finite 1 y = 0 := by
  rw [show (4:ℕ) = 2*2 by rfl,mul_nsmul]
  by_cases zero : y.val = 0
  · rw [C.double_zero_y 1 y zero,smul_zero]
  obtain ⟨z,e⟩ := C.tangent 1 y zero
  have t : C.finite (doubleX A B 1 y.val) z = (2:ℕ) • C.finite 1 y := e
  rw [← t]
  exact C.double_zero_x nz _ _ (double_one shape nz y zero)

theorem exceptional (shape : p%4 = 3) (nz : B ≠ 0) (g : G) (small : C.coord g < 2) :
    (4:ℕ) • g = 0 := by
  obtain ⟨pt,rfl⟩ := C.ofPoint.surjective g
  rcases pt with _|⟨x,y⟩
  · rw [C.infinity,smul_zero]
  change C.coord (C.finite x y) < 2 at small
  rw [C.coord_finite] at small
  change (4:ℕ) • C.finite x y = 0
  rcases (by omega : x.val = 0 ∨ x.val = 1) with zero|one
  · have zx : x = 0 := by rw [← ZMod.natCast_zmod_val x,zero,Nat.cast_zero]
    rw [show (4:ℕ) = 2*2 by rfl,mul_nsmul,C.double_zero_x nz x y zx,smul_zero]
  · have ox : x = 1 := by rw [← ZMod.natCast_zmod_val x,one,Nat.cast_one]
    subst x
    exact C.four_one shape nz y

#print axioms coord_infinity
#print axioms coord_finite
#print axioms range
#print axioms nonidentity
#print axioms same_abscissa
#print axioms double_zero_y
#print axioms double_zero_x
#print axioms four_one
#print axioms exceptional
end Chart
#print axioms slope_one
#print axioms double_one
end
end Chord.Affine
