import Digits
import Profile

/-! Construct the square/multiply trace from complete digit scans. This
    discharges the Execution premise for every supported profile and every
    canonical encoded input, without assuming correct intermediate powers. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

structure Active (B n p : Nat) (xs : List Nat) : Prop where
  size : xs.length=n
  limbs : good B xs
  small : number B xs < p

def digitPower (U B f : Nat) (ps base : List Nat) :
    List Bool → List Nat → List Nat
  | [], s => s
  | false::bits, s => digitPower U B f ps base bits (digitMul U B f ps s s)
  | true::bits, s =>
    let sq := digitMul U B f ps s s
    digitPower U B f ps base bits (digitMul U B f ps sq base)

variable {U B n cap f p one rr a : Nat} {inv leg : String}
variable {ps xs ys init : List Nat}

theorem array_mul (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (y : Active B n p ys) :
    let out := digitMul U B f ps xs ys
    Active B n p out ∧ law (B^n) p (number B xs) (number B ys) (number B out) := by
  obtain ⟨_,_,pos,_,_,space,hf,factor,_⟩ := spec.layout
  cases n with
  | zero => omega
  | succ k =>
    subst p
    have result := mul_eq w hf hp x.limbs y.limbs len x.size y.size (by omega) factor y.small
    exact ⟨⟨result.1.trans len,result.2.1,result.2.2.1⟩,result.2.2⟩

theorem digit_execution (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (start : Active B n p init) (bits : List Bool) :
    let out := digitPower U B f ps xs bits init
    Active B n p out ∧ Execution (B^n) p (number B xs) (number B init) bits (number B out) := by
  induction bits generalizing init with
  | nil => exact ⟨start,Execution.done _⟩
  | cons bit bits ih =>
    have sq := array_mul w spec hp len pm start start
    cases bit with
    | false =>
      have next := ih sq.1
      exact ⟨next.1,Execution.zero sq.2 next.2⟩
    | true =>
      have mul := array_mul w spec hp len pm sq.1 x
      have next := ih mul.1
      exact ⟨next.1,Execution.one sq.2 mul.2 next.2⟩

def digitInv (U B f : Nat) (ps init xs : List Nat) (inv : String) : Bool × List Nat :=
  (decide (number B xs≠0), digitPower U B f ps xs (readBits inv) init)

/-- Correct return status, canonical output, zero behavior, and inverse
    identity checked by feeding the result back to the same digit loop. -/
theorem inverse_digits (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (start : Active B n p init)
    (ax : number B xs=encode (B^n) p a) (initial : number B init=one) :
    let out := digitInv U B f ps init xs inv
    Active B n p out.2 ∧ (out.1=true ↔ a%p≠0) ∧
    (out.1=false → number B out.2=0) ∧
    (out.1=true → number B (digitMul U B f ps xs out.2)=one) := by
  have result := digit_execution w spec hp len pm x start (readBits inv)
  have trace := result.2
  rw [ax,initial] at trace
  have math := spec.inverse trace
  have back := (array_mul w spec hp len pm x result.1).2
  rw [ax] at back
  have factor := spec.layout.2.2.2.2.2.2.2.1
  unfold digitInv
  dsimp only
  refine ⟨result.1,?_,?_,?_⟩
  · simp [ax,zero_status factor]
  · intro h
    apply math.1
    simpa [ax] using h
  · intro h
    exact math.2 (by simpa [ax] using h) back

def digitLeg (U B cap f : Nat) (ps init xs : List Nat) (leg : String) : Int :=
  let out := digitPower U B f ps xs (readBits leg) init
  let z := scan (subColumn U B) (padded cap out) (padded cap init) 0
  2 * (if number B z.1 = 0 then 1 else 0) - 1 + (if number B xs=0 then 1 else 0)

theorem character_digits (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (x : Active B n p xs) (start : Active B n p init)
    (ax : number B xs=encode (B^n) p a) (initial : number B init=one) :
    let code := digitLeg U B cap f ps init xs leg
    (code=0 ↔ a%p=0) ∧ (code=1 ↔ a%p≠0 ∧ SquareClass a p) ∧
    (code = -1 ↔ a%p≠0 ∧ ¬ SquareClass a p) := by
  have result := digit_execution w spec hp len pm x start (readBits leg)
  have trace := result.2
  rw [ax,initial] at trace
  have math := spec.character trace
  have hb := spec.layout.2.1
  have fit := spec.layout.2.2.2.1
  have paddedOut := pad_exact hb result.1.limbs (result.1.size ▸ fit : _ ≤ cap)
  have paddedOne := pad_exact hb start.limbs (start.size ▸ fit : _ ≤ cap)
  have val := scan_minus_packed w.twice w.cut paddedOut.2.1 paddedOne.2.1
    (paddedOut.1.trans paddedOne.1.symm)
  have eq : digitLeg U B cap f ps init xs leg =
      legCode (B^cap) (number B (digitPower U B f ps xs (readBits leg) init))
        one (encode (B^n) p a) := by
    unfold digitLeg legCode
    dsimp only
    rw [val.1,paddedOut.1,paddedOut.2.2,paddedOne.2.2,initial,ax]
  rw [eq]
  exact math

#print axioms array_mul
#print axioms digit_execution
#print axioms inverse_digits
#print axioms character_digits
end Chord.C90.Limbs
