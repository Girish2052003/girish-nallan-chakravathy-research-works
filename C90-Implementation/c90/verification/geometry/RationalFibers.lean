import Mathlib.Algebra.Field.ZMod
import Mathlib.Data.ZMod.Units
import Mathlib.GroupTheory.OrderOfElement
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Tactic.Ring

/-! Counting rational points on the Montgomery curve and its quadratic
    twist by their affine abscissae, including all zero fibers. -/
namespace Chord.Affine
open Fintype
noncomputable section

variable {p : ℕ} [Fact p.Prime]

def rhs (A x : ZMod p) := x^3+A*x^2+x

abbrev Root (B t : ZMod p) := {y : ZMod p // B*y^2 = t}
abbrev FinitePoint (A B : ZMod p) := Σ x : ZMod p, Root B (rhs A x)
abbrev Point (A B : ZMod p) := Option (FinitePoint A B)

/-- A profile field has odd characteristic. -/
theorem two_ne (shape : p%4 = 3) : (2 : ZMod p) ≠ 0 := by
  intro eq
  have two := congrArg ZMod.val eq
  rw [ZMod.val_ofNat,ZMod.val_zero,Nat.mod_eq_of_lt (by omega : 2 < p)] at two
  omega

theorem signs_distinct (shape : p%4 = 3) {y : ZMod p} (ne : y ≠ 0) : y ≠ -y := by
  intro eq
  have h : (2 : ZMod p)*y = 0 := by
    rw [two_mul]
    exact (neg_eq_iff_add_eq_zero.mp eq.symm)
  exact (mul_ne_zero (two_ne shape) ne) h

theorem fermat {y : ZMod p} (nz : y ≠ 0) : y^(p-1) = 1 := by
  let u := Units.mk0 y nz
  have t : u^Fintype.card (ZMod p)ˣ = 1 := pow_card_eq_one
  rw [Fintype.card_units,ZMod.card] at t
  have e := congrArg Units.val t
  rw [Units.val_pow_eq_pow_val] at e
  exact e

theorem minus_one_nonsquare (shape : p%4 = 3) (y : ZMod p) : y^2 ≠ -1 := by
  intro eq
  have nz : y ≠ 0 := by intro h; simp [h] at eq
  have four : y^4 = 1 := by
    rw [show 4=2*2 by rfl,pow_mul,eq]
    ring
  have t := fermat nz
  rw [show p-1 = 4*(p/4)+2 by omega,pow_add,pow_mul,four,one_pow,one_mul,eq] at t
  exact signs_distinct shape one_ne_zero t.symm

/-- At least one of the two equations is soluble at every abscissa.
    This uses only Fermat's theorem and p congruent to 3 modulo 4. -/
theorem cover (shape : p%4 = 3) (t : ZMod p) :
    Nonempty (Root 1 t) ∨ Nonempty (Root (-1) t) := by
  by_cases z : t = 0
  · exact Or.inl ⟨⟨0,by simp [z]⟩⟩
  let y := t^((p+1)/4)
  have e : (y^2)^2 = t^2 := by
    unfold y
    rw [← pow_mul,← pow_mul,show (p+1)/4*(2*2) = (p-1)+2 by omega,
      pow_add,fermat z,one_mul]
  rcases sq_eq_sq_iff_eq_or_eq_neg.mp e with h|h
  · exact Or.inl ⟨⟨y,by rw [one_mul,h]⟩⟩
  · exact Or.inr ⟨⟨y,by rw [h]; ring⟩⟩

theorem separate (shape : p%4 = 3) {t : ZMod p} (nz : t ≠ 0)
    (a : Root 1 t) (b : Root (-1) t) : False := by
  have bn : b.val ≠ 0 := by
    intro eq
    apply nz
    rw [← b.property,eq]
    ring
  apply minus_one_nonsquare shape (a.val / b.val)
  rw [div_pow]
  apply (div_eq_iff (pow_ne_zero _ bn)).mpr
  exact ((one_mul _).symm.trans a.property).trans b.property.symm

theorem same_sign {t B : ZMod p} (nonzero : B ≠ 0) (a b : Root B t) :
    a.val = b.val ∨ a.val = -b.val :=
  sq_eq_sq_iff_eq_or_eq_neg.mp (mul_left_cancel₀ nonzero (a.property.trans b.property.symm))

def opposite {B t : ZMod p} (a : Root B t) : Root B t :=
  ⟨-a.val,by rw [neg_sq,a.property]⟩

theorem ordinate_zero {B : ZMod p} (nonzero : B ≠ 0) (a : Root B 0) : a.val = 0 := by
  have t := (mul_eq_zero.mp a.property).resolve_left nonzero
  exact (sq_eq_zero_iff.mp t)

theorem root_zero {B : ZMod p} (nonzero : B ≠ 0) : card (Root B 0) = 1 := by
  let e : Root B 0 ≃ Unit := {
    toFun := fun _ => ()
    invFun := fun _ => ⟨0,by simp⟩
    left_inv := fun a => Subtype.ext (ordinate_zero nonzero a).symm
    right_inv := fun _ => rfl }
  exact (card_congr e).trans card_unique

theorem root_two (shape : p%4 = 3) {t B : ZMod p} (nonzero : B ≠ 0)
    (nz : t ≠ 0) (a : Root B t) : card (Root B t) = 2 := by
  have na : a.val ≠ 0 := by
    intro eq
    apply nz
    rw [← a.property,eq]
    ring
  have ne : a ≠ opposite a := fun e => signs_distinct shape na (congrArg Subtype.val e)
  let f := fun b : Bool => if b then a else opposite a
  have inj : Function.Injective f := by
    intro b c
    cases b <;> cases c <;> simp [f,ne,Ne.symm ne]
  have onto : Function.Surjective f := by
    intro z
    rcases same_sign nonzero z a with e|e
    · exact ⟨true,Subtype.ext e.symm⟩
    · exact ⟨false,Subtype.ext e.symm⟩
  exact (card_of_bijective ⟨inj,onto⟩).symm.trans card_bool

theorem fiber_sum (shape : p%4 = 3) (t : ZMod p) :
    card (Root 1 t) + card (Root (-1) t) = 2 := by
  by_cases z : t = 0
  · rw [z,root_zero one_ne_zero,root_zero (neg_ne_zero.mpr one_ne_zero)]
  rcases cover shape t with av|bv
  · obtain ⟨a⟩ := av
    have : IsEmpty (Root (-1) t) := ⟨separate shape z a⟩
    rw [root_two shape one_ne_zero z a,card_eq_zero,Nat.add_zero]
  · obtain ⟨b⟩ := bv
    have : IsEmpty (Root 1 t) := ⟨fun a => separate shape z a b⟩
    rw [card_eq_zero,Nat.zero_add,root_two shape (neg_ne_zero.mpr one_ne_zero) z b]

theorem order_sum (shape : p%4 = 3) (A : ZMod p) :
    card (Point A 1) + card (Point A (-1)) = 2*(p+1) := by
  rw [card_option,card_option,card_sigma,card_sigma,
    Nat.add_add_add_comm,← Finset.sum_add_distrib]
  simp only [fiber_sum shape,Finset.sum_const,Finset.card_univ,ZMod.card,smul_eq_mul]
  omega

#print axioms two_ne
#print axioms signs_distinct
#print axioms fermat
#print axioms minus_one_nonsquare
#print axioms cover
#print axioms separate
#print axioms same_sign
#print axioms ordinate_zero
#print axioms root_zero
#print axioms root_two
#print axioms fiber_sum
#print axioms order_sum
end
end Chord.Affine
