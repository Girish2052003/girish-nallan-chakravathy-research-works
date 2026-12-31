import Comparison
import DigitPower

/-! Reconstruction and active-limb postconditions. These lemmas provide
    a common interface to the arithmetic in the ZMod bridge. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

variable {U B n cap f p one rr : Nat} {inv leg : String}
variable {ps xs ys : List Nat}

theorem unique_digits (hx : good B xs) (hy : good B ys) (len : xs.length=ys.length)
    (eq : number B xs = number B ys) : xs=ys := by
  induction xs generalizing ys with
  | nil => simpa using len.symm
  | cons a xs ih =>
    cases ys with
    | nil => simp at len
    | cons b ys =>
      have e : a=b := by
        have h := (low_digit hx).trans ((congrArg (·%B) eq).trans (low_digit hy).symm)
        exact h
      subst b
      simp only [good,List.forall_mem_cons] at hx hy
      simp only [List.length_cons,Nat.succ.injEq] at len
      rw [number,number] at eq
      have tail := Nat.eq_of_mul_eq_mul_left (by omega : 0<B) (Nat.add_left_cancel eq)
      rw [ih hx.2 hy.2 len tail]

theorem active_prefix (hb : 0<B) (hx : good B xs) (fit : n≤xs.length)
    (small : number B xs<B^n) :
    (xs.take n).length=n ∧ good B (xs.take n) ∧
    number B (xs.take n)=number B xs ∧ padded xs.length (xs.take n)=xs := by
  have len : (xs.take n).length=n := by simpa using Nat.min_eq_left fit
  have g : good B (xs.take n) := fun x h => hx x (List.mem_of_mem_take h)
  have val := append_digits (xs.take n) (xs.drop n) B
  rw [List.take_append_drop,len] at val
  have z : number B (xs.drop n)=0 := by
    by_cases zero : number B (xs.drop n)=0
    · exact zero
    have le := Nat.mul_le_mul_left (B^n) (show 1≤number B (xs.drop n) by omega)
    rw [Nat.mul_one] at le
    omega
  rw [z,Nat.mul_zero,Nat.add_zero] at val
  have pad := pad_exact hb g (by rw [len]; exact fit : _ ≤ xs.length)
  exact ⟨len,g,val.symm,unique_digits pad.2.1 hx pad.1 (pad.2.2.trans val.symm)⟩

theorem array_add (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (y : Active B n p ys) :
    let out := digitAdd U B ps xs ys
    Active B n p out ∧ number B out = (number B xs + number B ys)%p := by
  have agg := add_eq w hp x.limbs y.limbs (x.size.trans len.symm) (y.size.trans len.symm)
  have num := agg.2.2
  rw [len,pm] at num
  have math := spec.add x.small y.small
  exact ⟨⟨agg.1.trans len,agg.2.1,by rw [num]; exact math.1⟩,num.trans math.2⟩

theorem array_sub (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (y : Active B n p ys) :
    let out := digitSub U B ps xs ys
    Active B n p out ∧ number B out = (number B xs + p - number B ys)%p := by
  have agg := sub_eq w hp x.limbs y.limbs (x.size.trans len.symm) (y.size.trans len.symm)
  have num := agg.2.2
  rw [len,pm] at num
  have math := spec.sub x.small y.small
  exact ⟨⟨agg.1.trans len,agg.2.1,by rw [num]; exact math.1⟩,num.trans math.2⟩

theorem array_half (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) :
    let out := digitHalf U B ps xs
    Active B n p out ∧ (2 * number B out)%p = number B xs := by
  have room := spec.layout.2.2.2.2.2.1
  have space : 2*number B ps ≤ B^ps.length := by rw [pm,len]; omega
  have agg := half_eq w hp x.limbs (x.size.trans len.symm) space (by rw [pm]; exact x.small)
  have num := agg.2.2
  rw [pm] at num
  have math := spec.halve x.small
  exact ⟨⟨agg.1.trans len,agg.2.1,by rw [num]; exact math.1⟩,
    by rw [num]; exact math.2⟩

#print axioms unique_digits
#print axioms active_prefix
#print axioms array_add
#print axioms array_sub
#print axioms array_half
end Chord.C90.Limbs
