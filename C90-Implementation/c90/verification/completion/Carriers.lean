import Primality
import Certificates
import Chord
import Mathlib.Algebra.BigOperators.Group.Finset.Basic
import Mathlib.Data.ZMod.Units
import Mathlib.Algebra.Field.ZMod

/- Forward evaluation in prime fields. Field values in this file are
   normalized values at the interfaces to ch_mul, ch_leg and ch_inv. -/
namespace Chord.Carriers
variable {p : ℕ} [Fact p.Prime]

def chi (x : ZMod p) := x^((p-1)/2)
def rhs (a x : ZMod p) := x * (x^2 + a*x + 1)

theorem power_order (x : ZMod p) (hx : x ≠ 0) : x^(p-1) = 1 := by
  let u := Units.mk0 x hx
  let s := ∏ i : (ZMod p)ˣ, i
  have t : (∏ i : (ZMod p)ˣ, u*i) = s :=
    Fintype.prod_equiv (Equiv.mulLeft u) _ (fun i => i) (fun _ => rfl)
  rw [Finset.prod_mul_distrib, Finset.prod_const, Finset.card_univ,
    Fintype.card_units, ZMod.card] at t
  have e : u^(p-1) = 1 :=
    mul_right_cancel (show u^(p-1)*s = 1*s by rw [one_mul]; exact t)
  simpa only [Units.val_pow_eq_pow_val, Units.val_mk0, Units.val_one] using
    congrArg (fun v : (ZMod p)ˣ => (v : ZMod p)) e

theorem inv_power (x : ZMod p) (hx : x ≠ 0) : x*x^(p-2) = 1 := by
  have h := (Fact.out : Nat.Prime p).two_le
  rw [← pow_succ', show p-2+1 = p-1 by omega, power_order x hx]

theorem square_chi (mod4 : p % 4 = 3) (x : ZMod p) (hx : x ≠ 0) :
    chi (x^2) = 1 := by
  rw [chi, ← pow_mul, show 2*((p-1)/2) = p-1 by omega, power_order x hx]

theorem choices (mod4 : p % 4 = 3) (x : ZMod p) (hx : x ≠ 0) :
    chi x = 1 ∨ chi x = -1 := by
  apply sq_eq_one_iff.mp
  rw [chi, ← pow_mul, show ((p-1)/2)*2 = p-1 by omega, power_order x hx]

theorem minus (mod4 : p % 4 = 3) (x : ZMod p) : chi (-x) = -chi x := by
  unfold chi
  rw [show (p-1)/2 = 2*((p-1)/4) + 1 by omega, pow_succ, pow_mul,
    neg_sq, pow_succ x (2*((p-1)/4)), pow_mul]
  ring

theorem nonsquare (mod4 : p % 4 = 3) (a : ZMod p) (h : chi a = -1) (x : ZMod p) :
    x^2 ≠ a := by
  letI : Fact (2 < p) := ⟨by omega⟩
  rintro rfl
  by_cases e : x = 0
  · have pos : 0 < (p-1)/2 := by omega
    rw [e, zero_pow (by decide : 2 ≠ 0), chi, zero_pow pos.ne'] at h
    exact neg_ne_zero.mpr one_ne_zero h.symm
  · exact ZMod.neg_one_ne_one (n := p) (h.symm.trans (square_chi mod4 x e))

theorem quadratic (mod4 : p % 4 = 3) (a : ZMod p) (valid : chi (a^2-4) = -1)
    (x : ZMod p) : x^2 + a*x + 1 ≠ 0 := by
  intro e
  apply nonsquare mod4 _ valid (2*x+a)
  calc
    _ = a^2 - 4 + 4*(x^2 + a*x + 1) := by ring
    _ = _ := by rw [e]; ring

theorem signs (mod4 : p % 4 = 3) (a r x : ZMod p)
    (valid : chi (a^2-4) = -1) (hr : r ≠ 0) (hx : x ≠ 0)
    (eq : a = (r^2-1)*x) :
    rhs a x ≠ 0 ∧ rhs a (-a-x) ≠ 0 ∧
    chi (rhs a (-a-x)) = -chi (rhs a x) := by
  have nz : rhs a x ≠ 0 := mul_ne_zero hx (quadratic mod4 a valid x)
  have link : rhs a (-a-x) = -(r^2 * rhs a x) := by
    rw [eq]
    unfold rhs
    ring
  refine ⟨nz, ?_, ?_⟩
  · rw [link]
    exact neg_ne_zero.mpr (mul_ne_zero (pow_ne_zero _ hr) nz)
  · rw [link, minus mod4, chi, mul_pow, ← chi, square_chi mod4 r hr, one_mul]
    rfl

def first (a r : ZMod p) := if a = 0 then r else a/(r^2-1)
def denom (a r : ZMod p) := if a = 0 then (1 : ZMod p) else r^2-1

theorem carrier_pair (mod4 : p % 4 = 3) (a r : ZMod p)
    (valid : chi (a^2-4) = -1) (lo : 2 ≤ r.val) (hi : r.val < p-1) :
    let x := first a r
    let y := -a-x
    let d := denom a r
    d ≠ 0 ∧ x*d = (if a = 0 then r else a) ∧
    rhs a x ≠ 0 ∧ rhs a y ≠ 0 ∧
    chi (rhs a y) = -chi (rhs a x) ∧
    chi (d^4 * rhs a x) = chi (rhs a x) ∧
    (chi (rhs a x) = 1 ∨ chi (rhs a x) = -1) := by
  letI : Fact (1 < p) := ⟨by omega⟩
  have hr : r ≠ 0 := by intro e; rw [e, ZMod.val_zero] at lo; omega
  have hd : r^2-1 ≠ 0 := by
    intro e
    rcases sq_eq_one_iff.mp (sub_eq_zero.mp e) with h | h
    · rw [h, ZMod.val_one] at lo; omega
    · rw [h, ZMod.neg_val, if_neg one_ne_zero, ZMod.val_one] at hi; omega
  have aux : denom a r ≠ 0 ∧ first a r * denom a r = (if a = 0 then r else a) := by
    by_cases h : a = 0
    · simp [denom,first,h]
    · simp [denom,first,h,hd]
  have pair : rhs a (first a r) ≠ 0 ∧ rhs a (-a-first a r) ≠ 0 ∧
      chi (rhs a (-a-first a r)) = -chi (rhs a (first a r)) := by
    by_cases h : a = 0
    · have e : first a r = r := if_pos h
      rw [e]
      have nz : rhs a r ≠ 0 := mul_ne_zero hr (quadratic mod4 a valid r)
      have link : rhs a (-a-r) = -rhs a r := by rw [h]; unfold rhs; ring
      rw [link, minus mod4]
      exact ⟨nz, neg_ne_zero.mpr nz, rfl⟩
    · apply signs mod4 a r _ valid hr
      · rw [first, if_neg h]
        exact div_ne_zero h hd
      · rw [first, if_neg h, mul_div_cancel₀ _ hd]
  refine ⟨aux.1,aux.2,pair.1,pair.2.1,pair.2.2,?_,choices mod4 _ pair.1⟩
  have scale : chi (denom a r ^ 4) = 1 := by
    rw [show (4 : ℕ) = 2*2 by decide, pow_mul]
    exact square_chi mod4 _ (pow_ne_zero _ aux.1)
  unfold chi at *
  rw [mul_pow, scale, one_mul]

end Chord.Carriers

namespace Chord.Carriers
open Chord.Certificates

/-- Conditions needed by the fixed masking rule in point.c. -/
structure Profile (p bits : ℕ) : Prop where
  prime : p.Prime
  mod4 : p % 4 = 3
  large : 3 < p
  lower : 2^(bits-1) ≤ p-1
  upper : p < 2^bits

theorem profile128 : Profile (modulus factors128) 520 :=
  ⟨Chord.Primality.p128, by decide +kernel, by decide +kernel,
    by decide +kernel, by decide +kernel⟩
theorem profile192 : Profile (modulus factors192) 777 :=
  ⟨Chord.Primality.p192, by decide +kernel, by decide +kernel,
    by decide +kernel, by decide +kernel⟩
theorem profile256 : Profile (modulus factors256) 1030 :=
  ⟨Chord.Primality.p256, by decide +kernel, by decide +kernel,
    by decide +kernel, by decide +kernel⟩

variable {p bits : ℕ}

def param (p bits raw : ℕ) : ZMod p := ↑(max 2 (raw % 2^(bits-1)))

theorem parameter_range (c : Profile p bits) (raw : ℕ) :
    2 ≤ (param p bits raw).val ∧ (param p bits raw).val < p-1 := by
  have lg := c.large
  have lo := c.lower
  have t := Nat.mod_lt raw (show 0 < 2^(bits-1) from Nat.pow_pos (by decide))
  rw [param, ZMod.val_cast_of_lt (by omega)]
  omega

/-- Model the two tests (nonzero and power different from one) of
    ch_leg(a^2 - 4) = -1 on normalized values. -/
theorem batch_orientation (c : Profile p bits) (raw : ℕ) (a : ZMod p)
    (nz : a^2-4 ≠ 0) (test : (a^2-4)^((p-1)/2) ≠ 1) :
    letI : Fact p.Prime := ⟨c.prime⟩
    let r := param p bits raw
    let x := first a r
    let z := denom a r
    let y := -a-x
    let bit := chi (z^4 * rhs a x) = 1
    letI := Classical.propDecidable bit
    z ≠ 0 ∧ x*z = (if a = 0 then r else a) ∧ y*z = -(a*z+x*z) ∧
    chi (rhs a (if bit then x else y)) = 1 ∧
    chi (rhs a (if bit then y else x)) = -1 := by
  letI : Fact p.Prime := ⟨c.prime⟩
  letI : Fact (2 < p) := ⟨lt_trans (by decide : 2 < 3) c.large⟩
  have ok := (choices c.mod4 _ nz).resolve_left test
  obtain ⟨l,u⟩ := parameter_range c raw
  obtain ⟨d,xx,_,_,opp,proj,pm⟩ := carrier_pair c.mod4 a _ ok l u
  dsimp only
  refine ⟨d, xx, by ring, ?_⟩
  split
  · rename_i h
    have e := proj.symm.trans h
    rw [opp,e]
    exact ⟨rfl,rfl⟩
  · rename_i h
    have e := pm.resolve_left (fun h' => h (proj.trans h'))
    rw [opp,e,neg_neg]
    exact ⟨rfl,rfl⟩

/-- Bit interpretation and value of public square-and-multiply. -/
def asNat (bs : List Bool) (start : ℕ) :=
  bs.foldl (fun j b => 2*j + b.toNat) start

def runPow (base : ZMod p) (bs : List Bool) (start : ZMod p) :=
  bs.foldl (fun x b => if b then x^2 * base else x^2) start

theorem runPow_spec (x : ZMod p) (bs : List Bool) (j : ℕ) :
    runPow x bs (x^j) = x^(asNat bs j) := by
  induction bs generalizing j with
  | nil => rfl
  | cons b bs ih =>
    have t : (if b then (x^j)^2*x else (x^j)^2) = x^(2*j+b.toNat) := by
      rw [Nat.mul_comm 2 j, pow_add, pow_mul]
      cases b <;> simp
    unfold runPow asNat
    rw [List.foldl_cons, List.foldl_cons, t]
    exact ih _

theorem inv_success (c : Profile p bits) (x : ZMod p) (nz : x ≠ 0)
    (bs : List Bool) (repr : asNat bs 0 = p-2) : x*runPow x bs 1 = 1 := by
  letI : Fact p.Prime := ⟨c.prime⟩
  have step := runPow_spec x bs 0
  rw [pow_zero,repr] at step
  rw [step, inv_power x nz]

/-- Ranking function for the normalized public abscissa in ch_valid.
    At x=0 the loop terminates. The branch at p-1 wraps to 0. -/
def remaining (x : ZMod p) := if x = 0 then 0 else p-x.val

theorem validate_decreases (c : Profile p bits) (x : ZMod p) (nz : x ≠ 0) :
    remaining (x+1) < remaining x := by
  letI : Fact p.Prime := ⟨c.prime⟩
  letI : Fact (1 < p) := ⟨lt_trans (by decide : 1 < 3) c.large⟩
  have lo := (ZMod.val_eq_zero x).not.mpr nz
  have hi := ZMod.val_lt x
  rw [remaining, remaining, if_neg nz]
  split
  · omega
  · rename_i nx
    have ne := (ZMod.val_eq_zero (x+1)).not.mpr nx
    rw [ZMod.val_add, ZMod.val_one] at ne ⊢
    have no : x.val+1 ≠ p := by intro e; rw [e,Nat.mod_self] at ne; contradiction
    rw [Nat.mod_eq_of_lt (by omega)]
    omega

theorem collect_decreases (n : ℕ) (h : 2 ≤ n) :
    0 < n/2 ∧ n/2 < n ∧ 0 < n-n/2 ∧ n-n/2 < n := by omega

#print axioms power_order
#print axioms inv_power
#print axioms choices
#print axioms quadratic
#print axioms carrier_pair
#print axioms profile128
#print axioms profile192
#print axioms profile256
#print axioms parameter_range
#print axioms batch_orientation
#print axioms runPow_spec
#print axioms inv_success
#print axioms validate_decreases
#print axioms collect_decreases
end Chord.Carriers
