import Memory

namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def execute (U B f : Nat) (ps ys : List Nat) : List Nat → List Nat → List Nat
  | [], t => t
  | x::xs, t => execute U B f ps ys xs (inPlace U B f x ps ys t)

def memoryProduct (U B f : Nat) (ps xs ys : List Nat) : Nat :=
  let t := execute U B f ps ys xs (List.replicate ps.length 0)
  conditionalSub (B^ps.length) (number B ps) (number B t)

variable {U B f x n : Nat} {ps xs ys ds : List Nat}

theorem size_body (pl : ps.length = n+1) (yl : ys.length = n+1)
    (dl : ds.length = n+1) :
    (body U B f x ps ys ds).length = n+1 := by
  let first := row U B x ys ds 0
  have fl : first.1.length = ps.length :=
    (row_length (dl.trans yl.symm)).trans (yl.trans pl.symm)
  have sl := row_length (U:=U) (B:=B) (x:=multiplier U B f first.1) (carry:=0) fl
  change ((_ ++ [_]) : List Nat).length = _
  rw [List.length_append, List.length_tail, sl, pl]
  simp

theorem execute_eq (pl : ps.length = n+1) (yl : ys.length = n+1)
    (dl : ds.length = n+1) :
    execute U B f ps ys xs ds = rounds U B f ps ys xs ds := by
  induction xs generalizing ds with
  | nil => rfl
  | cons x xs ih =>
    rw [execute, rounds, in_place_eq pl yl dl]
    exact ih (size_body pl yl dl)

theorem memory_product_eq (pl : ps.length = n+1) (yl : ys.length = n+1) :
    memoryProduct U B f ps xs ys = product U B f ps xs ys := by
  unfold memoryProduct product
  rw [execute_eq pl yl (show (List.replicate ps.length (0 : Nat)).length = n+1 by simp [pl])]

theorem memory_exact (hu : B*B ≤ U) (hf : f<B)
    (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (pl : ps.length=n+1) (xl : xs.length=n+1) (yl : ys.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1))
    (factor : (1+f*number B ps)%B=0) (yval : number B ys < number B ps) :
    let r := memoryProduct U B f ps xs ys
    r < number B ps ∧ (B^(n+1)*r)%number B ps =
        (number B xs * number B ys)%number B ps := by
  rw [memory_product_eq pl yl]
  exact product_exact hu hf hp hx hy pl xl yl room factor yval

#print axioms size_body
#print axioms execute_eq
#print axioms memory_product_eq
#print axioms memory_exact
end Chord.C90.Limbs
