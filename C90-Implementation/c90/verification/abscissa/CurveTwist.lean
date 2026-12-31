import ScalarBits
import ScanRepresentatives

/-! A projective pair lifts to exactly one active group component
    for each coordinate traversed by the validator. A scalar multiple
    of such a lift may be zero on both sides. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective
open Chord.C90.Limbs Chord.C90.Montgomery

variable {p : ℕ} [Fact p.Prime] {A B n d : ZMod p}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T} {D : XP p} {z : G × T}

theorem regular_of_discriminant (disc : Admissible A) : regular A := by
  constructor
  · intro h
    have e : A = -2 := eq_neg_of_add_eq_zero_left h
    apply disc 0
    rw [e]
    ring
  · intro h
    apply disc 0
    rw [sub_eq_zero.mp h]
    ring

structure Setup (C : Chart A 1 G) (W : Chart A (-1) T) (n d : ZMod p) : Prop where
  shape : p%4 = 3
  disc : Admissible A
  curve : Secants C
  twist : Secants W
  constants : ratio A n d

namespace Setup
theorem left (cfg : Setup C W n d) : Parameters C n d :=
  ⟨two_ne cfg.shape,regular_of_discriminant cfg.disc,one_ne_zero,cfg.curve,cfg.constants⟩

theorem right (cfg : Setup C W n d) : Parameters W n d :=
  ⟨two_ne cfg.shape,regular_of_discriminant cfg.disc,neg_ne_zero.mpr one_ne_zero,
    cfg.twist,cfg.constants⟩

end Setup

def Lift (C : Chart A 1 G) (W : Chart A (-1) T) (D : XP p) (z : G × T) : Prop :=
  (z.2 = 0 ∧ Rep C D z.1) ∨ (z.1 = 0 ∧ Rep W D z.2)

theorem selected_rep (H : Chart A B G) (x : ZMod p) (nz : H.select x ≠ 0) :
    Rep H (x,1) (H.select x) := by
  have yes := (H.selected x).mp nz
  rw [Chart.select,dif_pos yes]
  exact unit_affine H _ _

def input (p : ℕ) (i : ℕ) : XP p := (i,1)

theorem input_lift (C : Chart A 1 G) (W : Chart A (-1) T) (shape : p%4 = 3)
    (disc : Admissible A) (i : ℕ) (lo : 2 ≤ i) (hi : i < p) :
    Lift C W (input p i) (pair C W i) := by
  rcases scan_entry C W shape disc i lo hi with ⟨a,_,b⟩|⟨a,b,_⟩
  · exact Or.inl ⟨b,selected_rep C _ a⟩
  · exact Or.inr ⟨a,selected_rep W _ b⟩

def checked (n d : ZMod p) (D : XP p) (k : ℕ) : Option (XP p) :=
  if k = 0 then none else
    let out := multiple n d D (Words.tail k) (parity k)
    if out.2 then some out.1 else none

namespace Lift
variable (lift : Lift C W D z)

include lift in
theorem alive : Chord.Projective.alive D :=
  lift.elim (fun h => h.2.valid) (fun h => h.2.valid)

include lift in
theorem zero_test : D.2 = 0 ↔ z = 0 := by
  constructor
  · intro zero
    rcases lift with ⟨a,b⟩|⟨a,b⟩
    · exact Prod.ext (b.z_zero.mp zero) a
    · exact Prod.ext a (b.z_zero.mp zero)
  · intro zero
    subst z
    exact lift.elim (fun h => h.2.z_zero.mpr rfl) (fun h => h.2.z_zero.mpr rfl)

include lift in
theorem x_zero (hx : D.1 = 0) : (2:ℕ) • z = 0 := by
  rcases lift with ⟨a,b⟩|⟨a,b⟩
  · exact Prod.ext (b.killed_by_two one_ne_zero hx) (by change (2:ℕ) • z.2 = 0; rw [a,smul_zero])
  · exact Prod.ext (by change (2:ℕ) • z.1 = 0; rw [a,smul_zero])
      (b.killed_by_two (neg_ne_zero.mpr one_ne_zero) hx)

include lift in
theorem odd_leaf {q : ℕ} (odd : q%2 = 1) (ann : q • z = 0) (live : D.2 ≠ 0) :
    D.1 ≠ 0 := by
  intro hx
  have t := reduce_parity q (lift.x_zero hx)
  rw [ann,odd,one_smul] at t
  exact live (lift.zero_test.mpr t.symm)

variable (cfg : Setup C W n d) {k : ℕ}

include lift cfg in
theorem scalar (pos : 0 < k) :
    (multiple n d D (Words.tail k) (parity k)).2 = true ∧
      Lift C W (evaluate n d D k) (k • z) := by
  rcases lift with ⟨a,b⟩|⟨a,b⟩
  · have t := evaluate_rep cfg.left b pos
    exact ⟨t.1,Or.inl ⟨by change k • z.2 = 0; rw [a,smul_zero],t.2⟩⟩
  · have t := evaluate_rep cfg.right b pos
    exact ⟨t.1,Or.inr ⟨by change k • z.1 = 0; rw [a,smul_zero],t.2⟩⟩

include lift cfg in
theorem success (pos : 0 < k) :
    checked n d D k = some (evaluate n d D k) ∧ Lift C W (evaluate n d D k) (k • z) := by
  have t := lift.scalar cfg pos
  exact ⟨by simp only [checked,if_neg (ne_of_gt pos),t.1,if_true,evaluate],t.2⟩

include lift cfg in
theorem words {b : ℕ} {xs : List ℕ} (width : 0 < b) (ok : good (2^b) xs)
    (value : number (2^b) xs = k) (pos : 0 < k) :
    call n d D b xs = some (evaluate n d D k,true) ∧ Lift C W (evaluate n d D k) (k • z) := by
  have t := lift.scalar cfg pos
  refine ⟨?_,t.2⟩
  rcases lift with ⟨_,e⟩|⟨_,e⟩
  · exact (positive_call cfg.left e width ok value pos).1
  · exact (positive_call cfg.right e width ok value pos).1

#print axioms alive
#print axioms zero_test
#print axioms x_zero
#print axioms odd_leaf
#print axioms scalar
#print axioms success
#print axioms words
end Lift
#print axioms regular_of_discriminant
namespace Setup
#print axioms left
#print axioms right
end Setup
#print axioms selected_rep
#print axioms input_lift
end Chord.Abscissa
