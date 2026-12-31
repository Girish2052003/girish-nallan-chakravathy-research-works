import Round

namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def rounds (U B f : Nat) (ps ys : List Nat) : List Nat → List Nat → List Nat
  | [], t => t
  | x::xs, t => rounds U B f ps ys xs (body U B f x ps ys t)

/-- Initialize to zero, consume each active digit, then do one final
    conditional subtraction. Inputs list the least significant digit first. -/
def product (U B f : Nat) (ps xs ys : List Nat) : Nat :=
  let t := rounds U B f ps ys xs (List.replicate ps.length 0)
  conditionalSub (B^ps.length) (number B ps) (number B t)

variable {U B f n : Nat} {ps xs ys ts : List Nat}

theorem rounds_exact (hu : B*B ≤ U) (hf : f<B)
    (hp : good B ps) (hx : good B xs) (hy : good B ys) (ht : good B ts)
    (pl : ps.length=n+1) (yl : ys.length=n+1) (tl : ts.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1))
    (factor : (1+f*number B ps)%B=0)
    (yval : number B ys < number B ps) (tval : number B ts < 2 * number B ps) :
    let out := rounds U B f ps ys xs ts
    out.length=n+1 ∧ good B out ∧
    number B out = run B (number B ps) f (number B ys) xs (number B ts) := by
  induction xs generalizing ts with
  | nil => exact ⟨tl, ht, rfl⟩
  | cons x xs ih =>
    simp only [good, List.forall_mem_cons] at hx
    have result := body_exact hu hx.1 hf hp hy ht pl yl tl room factor yval tval
    have bound := step_bound (f:=f) tval hx.1 yval
    rw [← result.2.2] at bound
    have next := ih hx.2 result.2.1 result.1 bound
    rw [rounds, run, ← result.2.2]
    exact next

theorem initialized (B n : Nat) :
    number B (List.replicate n 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp [List.replicate_succ, number, ih]

theorem product_exact (hu : B*B ≤ U) (hf : f<B)
    (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (pl : ps.length=n+1) (xl : xs.length=n+1) (yl : ys.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1))
    (factor : (1+f*number B ps)%B=0) (yval : number B ys < number B ps) :
    let r := product U B f ps xs ys
    r < number B ps ∧ (B^(n+1)*r)%number B ps =
        (number B xs * number B ys)%number B ps := by
  have zero : good B (List.replicate ps.length 0) := by
    intro x h
    obtain ⟨_,hx⟩ := List.mem_replicate.mp h
    omega
  have tl : (List.replicate ps.length (0 : Nat)).length = n+1 := by simp [pl]
  have zval : number B (List.replicate ps.length 0) < 2*number B ps := by
    rw [initialized]; omega
  have a := rounds_exact hu hf hp hx hy zero pl yl tl room factor yval zval
  have bound := digits_bound a.2.1
  rw [a.1, ← pl] at bound
  have result := canonical (f:=f) xs factor yval hx
  rw [xl] at result
  unfold product
  dsimp only
  rw [conditional_sub_eq bound, a.2.2, initialized]
  exact result

#print axioms rounds_exact
#print axioms initialized
#print axioms product_exact
end Chord.C90.Limbs
