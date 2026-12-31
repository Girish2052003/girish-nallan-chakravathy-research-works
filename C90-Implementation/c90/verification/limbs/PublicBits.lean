import DigitPower

/-! Reconstruction of public exponents from full-capacity subtraction and
    descending reads. This is a second route to the profile's schedules,
    independent of the captured bit strings. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def descending (x : Nat) : Nat → List Bool
  | 0 => []
  | k+1 => decide (x / 2^k % 2 = 1) :: descending x k

def showBits (xs : List Bool) := String.mk (xs.map (fun b => if b then '1' else '0'))

/-- Only the upper-bound part of bits_case is needed. A count including
    superfluous leading zeroes would still give the same power. -/
def Count (x width k : Nat) :=
  k≤width ∧ ∀ i, k≤i → i<width → x / 2^i % 2 = 0

def exponent (U B : Nat) (xs ys : List Nat) :=
  number B (scan (subColumn U B) xs ys 0).1

def schedule (U B : Nat) (xs ys : List Nat) (k : Nat) :=
  showBits (descending (exponent U B xs ys) k)

variable {U B cap width n f p one rr x k bits : Nat}
variable {inv leg : String} {ps hs smallOne smallTwo : List Nat}

theorem bit_roundtrip (xs : List Bool) : readBits (showBits xs) = xs := by
  change (xs.map (fun b => if b then '1' else '0')).map (· == '1') = xs
  induction xs with
  | nil => rfl
  | cons b xs ih =>
    rw [List.map_cons,List.map_cons,ih]
    cases b <;> rfl

theorem descending_value (x start k : Nat) :
    value start (descending x k) = start*2^k + x%2^k := by
  induction k generalizing start with
  | zero => simp [descending,value,Nat.mod_one]
  | succ k ih =>
    rw [descending,Nat.pow_succ,Nat.mod_mul]
    rcases Nat.mod_two_eq_zero_or_one (x/2^k) with h|h
    · simp [h,value,ih,Nat.mul_assoc,Nat.mul_comm 2 (2^k)]
    · simp [h,value,ih,Nat.add_mul,Nat.mul_assoc,Nat.mul_comm 2 (2^k)]
      omega

theorem leading_clear (fit : x<2^width) (count : Count x width k) : x<2^k := by
  induction width with
  | zero =>
    have : k=0 := by have := count.1; omega
    rwa [this]
  | succ w ih =>
    by_cases same : k=w+1
    · rwa [same]
    have le : k≤w := by have := count.1; omega
    have hh := count.2 w le (by omega)
    have reduced : x=x%2^w := by
      calc
        x = x%2^(w+1) := (Nat.mod_eq_of_lt fit).symm
        _ = x%2^w := by rw [Nat.pow_succ,Nat.mod_mul,hh,Nat.mul_zero,Nat.add_zero]
    have fit' : x<2^w := by
      conv => lhs; rw [reduced]
      exact Nat.mod_lt _ (Nat.pow_pos (by decide))
    exact ih fit' ⟨le,fun i lo hi => count.2 i lo (by omega)⟩

theorem control_value (w : Width U B) (radix : B=2^bits)
    (hp : good B ps) (hh : good B hs) (pl : ps.length=cap) (hl : hs.length=cap)
    (le : number B hs≤number B ps)
    (count : Count (exponent U B ps hs) (cap*bits) k) :
    value 0 (readBits (schedule U B ps hs k)) = number B ps-number B hs := by
  have work := scan_minus w.twice w.cut hp hh (pl.trans hl.symm) (show 0<2 by decide)
  have size := digits_bound work.2.1
  rw [work.1,pl,show B^cap=2^(cap*bits) by rw [radix,← Nat.pow_mul,Nat.mul_comm bits cap]] at size
  have fit : exponent U B ps hs<2^k := leading_clear size count
  have val := (scan_minus_packed w.twice w.cut hp hh (pl.trans hl.symm)).1
  rw [no_borrow (digits_bound hp) le] at val
  unfold schedule
  rw [bit_roundtrip,descending_value,Nat.zero_mul,Nat.zero_add,Nat.mod_eq_of_lt fit]
  exact val

/-- Turn the binary scans of the two integers computed in field.c into a
    Profile directly usable by inverse_digits and character_digits. -/
theorem control_profile (w : Width U B) (radix : B=2^bits)
    (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (hh : good B hs) (h1 : good B smallOne) (h2 : good B smallTwo)
    (pl : ps.length=cap) (hl : hs.length=cap) (ol : smallOne.length=cap)
    (tl : smallTwo.length=cap)
    (pm : number B ps=p) (hm : number B hs=(p+1)/2)
    (om : number B smallOne=1) (tm : number B smallTwo=2)
    (i j : Nat)
    (ci : Count (exponent U B ps smallTwo) (cap*bits) i)
    (cj : Count (exponent U B hs smallOne) (cap*bits) j) :
    Profile B n cap f p one rr (schedule U B ps smallTwo i) (schedule U B hs smallOne j) := by
  have prime := spec.prime.1
  apply profile_laws spec.prime spec.layout
  · rw [control_value w radix hp h2 pl tl (by omega) ci,pm,tm]
  · rw [control_value w radix hh h1 hl ol (by omega) cj,hm,om]
    omega

#print axioms bit_roundtrip
#print axioms descending_value
#print axioms leading_clear
#print axioms control_value
#print axioms control_profile
end Chord.C90.Limbs
