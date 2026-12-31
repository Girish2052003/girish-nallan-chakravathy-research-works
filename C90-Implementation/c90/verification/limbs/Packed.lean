import Montgomery

/-! Interpretation of the finite-width postconditions in arithmetic.c.
    R denotes the active array radix. The packed low difference is the
    difference modulo R, including the case x < y. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def packedPlus (R x y : Nat) := (x + y) % R
def packedMinus (R x y : Nat) := (x + R - y) % R

def conditionalSub (R p x : Nat) :=
  if x < p then x else packedMinus R x p

def plusField (R p x y : Nat) := conditionalSub R p (packedPlus R x y)

def minusField (R p x y : Nat) :=
  let difference := packedMinus R x y
  if x < y then packedPlus R difference p else difference

def halfField (p x : Nat) := (if x % 2 = 1 then x + p else x) / 2

variable {R p x y t : Nat}

theorem no_borrow (hx : x < R) (h : y ≤ x) :
    packedMinus R x y = x-y := by
  unfold packedMinus
  rw [show x+R-y = x-y+R by omega, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]

theorem with_borrow (hy : y < R) (h : x < y) :
    packedMinus R x y = x+R-y := by
  exact Nat.mod_eq_of_lt (by omega)

theorem conditional_sub_eq (hx : x < R) :
    conditionalSub R p x = reduce p x := by
  unfold conditionalSub reduce
  split
  · rfl
  · exact no_borrow hx (by omega)

theorem reduce_eq_mod (h : t < 2*p) :
    reduce p t < p ∧ reduce p t = t%p := by
  unfold reduce
  split
  · exact ⟨by omega, (Nat.mod_eq_of_lt (by omega)).symm⟩
  · refine ⟨by omega, ?_⟩
    conv => rhs; lhs; rw [show t = (t-p)+p by omega]
    rw [Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]

theorem plus_field (hx : x < p) (hy : y < p) (hr : 2*p ≤ R) :
    plusField R p x y < p ∧ plusField R p x y = (x+y)%p := by
  have ht : x + y < R := by omega
  unfold plusField packedPlus
  rw [Nat.mod_eq_of_lt ht, conditional_sub_eq ht]
  exact reduce_eq_mod (by omega)

theorem minus_field (hx : x < p) (hy : y < p) (hr : 2*p ≤ R) :
    minusField R p x y < p ∧ minusField R p x y = (x+p-y)%p := by
  unfold minusField
  dsimp only
  split
  · rename_i h
    have hl : x+p-y < p := by omega
    unfold packedPlus
    rw [with_borrow (by omega : y < R) h,
        show x+R-y+p = (x+p-y)+R by omega, Nat.add_mod_right,
        Nat.mod_eq_of_lt (by omega : x+p-y < R), Nat.mod_eq_of_lt hl]
    exact ⟨hl, rfl⟩
  · rw [no_borrow (by omega : x < R) (by omega),
        show x+p-y = (x-y)+p by omega, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]
    exact ⟨by omega, rfl⟩

theorem half_field (hx : x < p) (odd : p%2 = 1) :
    halfField p x < p ∧ (2*halfField p x)%p = x := by
  unfold halfField
  split
  · rw [show 2*((x+p)/2) = x+p by omega, Nat.add_mod_right, Nat.mod_eq_of_lt hx]
    exact ⟨by omega, rfl⟩
  · rw [show 2*(x/2) = x by omega, Nat.mod_eq_of_lt hx]
    exact ⟨by omega, rfl⟩

#print axioms no_borrow
#print axioms with_borrow
#print axioms conditional_sub_eq
#print axioms reduce_eq_mod
#print axioms plus_field
#print axioms minus_field
#print axioms half_field
end Chord.C90.Limbs
