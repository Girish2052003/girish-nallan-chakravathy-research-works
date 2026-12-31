import Tangent
import CoordinatesScan

/-! Selection of one affine point up to sign at every nonzero
    abscissa passing the discriminant condition. The zero group
    component represents the side with no affine lift. -/
namespace Chord.Affine
open Chord.Validation
open scoped Classical
noncomputable section

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]

def Admissible (A : ZMod p) := ∀ z : ZMod p, z^2 ≠ A^2-4

theorem rhs_ne_zero (disc : Admissible A) (x : ZMod p) (nz : x ≠ 0) : rhs A x ≠ 0 := by
  intro eq
  have t : x * (x^2 + A*x + 1) = 0 := by rw [← eq,rhs]; ring
  have z := (mul_eq_zero.mp t).resolve_left nz
  apply disc (2*x+A)
  calc
    _ = 4*(x^2+A*x+1)+(A^2-4) := by ring
    _ = _ := by rw [z,mul_zero,zero_add]

namespace Chart
variable (C : Chart A B G)

def select (x : ZMod p) : G :=
  if has : Nonempty (Root B (rhs A x)) then C.finite x (Classical.choice has) else 0

theorem selected (x : ZMod p) :
    C.select x ≠ 0 ↔ Nonempty (Root B (rhs A x)) := by
  unfold select
  split
  · rename_i h
    exact iff_of_true (C.nonidentity _ _) h
  · rename_i h
    exact iff_of_false (fun eq => eq rfl) h

theorem select_coord (x : ZMod p) (nz : C.select x ≠ 0) :
    C.coord (C.select x) = x.val := by
  have h := (C.selected x).mp nz
  rw [select,dif_pos h,C.coord_finite]

theorem select_sign (nz : B ≠ 0) (x : ZMod p) (y : Root B (rhs A x)) :
    C.select x = C.finite x y ∨ C.select x = -C.finite x y := by
  rw [select,dif_pos (show Nonempty (Root B (rhs A x)) from ⟨y⟩)]
  exact C.same_abscissa nz x y _

theorem selected_lift (nz : B ≠ 0) (g : G) (lo : 2 ≤ C.coord g) :
    C.select (C.coord g) = g ∨ C.select (C.coord g) = -g := by
  obtain ⟨pt,rfl⟩ := C.ofPoint.surjective g
  rcases pt with _|⟨x,y⟩
  · rw [C.infinity,C.coord_infinity] at lo
    omega
  change C.select (C.coord (C.finite x y)) = C.finite x y ∨
    C.select (C.coord (C.finite x y)) = -C.finite x y
  rw [C.coord_finite,ZMod.natCast_zmod_val]
  exact C.select_sign nz x y

/-- The scan geometry contract follows from the actual affine chart
    laws. No distribution or enumeration premise is required. -/
def geometry (shape : p%4 = 3) (nz : B ≠ 0) (other : ℕ → T) :
    Geometry p (fun n => (C.select n,other n)) where
  coord := C.coord
  range := C.range
  exceptional := C.exceptional shape nz
  lift := C.selected_lift nz

#print axioms selected
#print axioms select_coord
#print axioms select_sign
#print axioms selected_lift
#print axioms geometry
end Chart

variable (C : Chart A 1 G) (W : Chart A (-1) T)

def pair (n : ℕ) := (C.select n,W.select n)

def curve_geometry (shape : p%4 = 3) : Geometry p (pair C W) :=
  C.geometry shape one_ne_zero (fun n => W.select n)

def twist_geometry (shape : p%4 = 3) : Geometry p (fun n => (pair C W n).swap) :=
  W.geometry shape (neg_ne_zero.mpr one_ne_zero) (fun n => C.select n)

theorem one_side (shape : p%4 = 3) (disc : Admissible A) (x : ZMod p) (nz : x ≠ 0) :
    (C.select x ≠ 0 ∧ W.select x = 0) ∨ (C.select x = 0 ∧ W.select x ≠ 0) := by
  have no := separate shape (rhs_ne_zero disc x nz)
  rcases cover shape (rhs A x) with a|b
  · left
    refine ⟨(C.selected x).mpr a,?_⟩
    by_contra ne
    exact no (Classical.choice a) (Classical.choice ((W.selected x).mp ne))
  · right
    refine ⟨?_,(W.selected x).mpr b⟩
    by_contra ne
    exact no (Classical.choice ((C.selected x).mp ne)) (Classical.choice b)

/-- A scan entry has exactly one nonidentity component, and that
    component has the original abscissa. -/
theorem scan_entry (shape : p%4 = 3) (disc : Admissible A) (n : ℕ) (lo : 2 ≤ n) (hi : n < p) :
    let pt := pair C W n
    (pt.1 ≠ 0 ∧ C.coord pt.1 = n ∧ pt.2 = 0) ∨
      (pt.1 = 0 ∧ pt.2 ≠ 0 ∧ W.coord pt.2 = n) := by
  have same : (n : ZMod p).val = n := by rw [ZMod.val_natCast,Nat.mod_eq_of_lt hi]
  have nz : (n : ZMod p) ≠ 0 := by
    intro eq
    rw [eq,ZMod.val_zero] at same
    omega
  rcases one_side C W shape disc _ nz with ⟨a,b⟩|⟨a,b⟩
  · exact Or.inl ⟨a,(C.select_coord _ a).trans same,b⟩
  · exact Or.inr ⟨a,b,(W.select_coord _ b).trans same⟩

include C W in
theorem group_sum [Fintype G] [Fintype T] (shape : p%4 = 3) :
    Fintype.card G + Fintype.card T = 2*(p+1) := by
  rw [← Fintype.card_congr C.ofPoint,← Fintype.card_congr W.ofPoint]
  exact order_sum shape A

#print axioms rhs_ne_zero
#print axioms one_side
#print axioms scan_entry
#print axioms group_sum
#print axioms curve_geometry
#print axioms twist_geometry
end
end Chord.Affine
