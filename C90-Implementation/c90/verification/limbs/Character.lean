import Residues

/-! The C routines use the two public exponents p−2 and (p−1)/2.
    For these fields p ≡ 3 mod 4, so a square root of an Euler residue
    is obtained by the exponent (p+1)/4. -/
namespace Chord.C90.Limbs
open Chord.Certificates

def SquareClass (a p : Nat) := ∃ x : Nat, (x^2)%p = a%p

variable {B f p n a x y out check R : Nat} {bits : List Bool}

theorem power_residue (eq : x%p = y%p) (k : Nat) : (x^k)%p = (y^k)%p := by
  induction k with
  | zero => rfl
  | succ k ih =>
    rw [Nat.pow_succ, Nat.pow_succ, Nat.mul_mod, Nat.mul_mod (y^k) y, ih, eq]

theorem euler_criterion (hp : Prime p) (h4 : p%4 = 3) (nz : a%p ≠ 0) :
    (a^((p-1)/2))%p=1 ↔ SquareClass a p := by
  constructor
  · intro test
    refine ⟨a^((p+1)/4), ?_⟩
    rw [← Nat.pow_mul, show (p+1)/4 * 2 = ((p-1)/2).succ by omega,
        Nat.pow_succ, Nat.mul_mod, test, Nat.one_mul, Nat.mod_mod]
  · rintro ⟨w, hw⟩
    have wn : w%p ≠ 0 := by
      intro h
      apply nz
      rw [← hw, Nat.pow_two, Nat.mul_mod, h, Nat.zero_mul, Nat.zero_mod]
    have eq := power_residue hw ((p-1)/2)
    rw [← Nat.pow_mul, show 2*((p-1)/2) = p-1 by omega, fermat hp wn] at eq
    exact eq.symm

theorem inverse_nonzero (hp : Prime p) (hf : (1+f*p)%B=0)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out)
    (schedule : value 0 bits = p-2) (nz : encode (B^n) p a ≠ 0)
    (back : law (B^n) p (encode (B^n) p a) out check) :
    check = B^n%p := by
  apply inverse_product hf hp.1 trace schedule _ back
  exact fermat hp (fun h => nz ((zero_status hf).mpr h))

theorem inverse_zero (hp : 3 ≤ p) (hf : (1+f*p)%B=0)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out)
    (schedule : value 0 bits = p-2) (zero : encode (B^n) p a = 0) :
    out=0 := by
  rw [power_exact hf trace, schedule]
  apply (zero_status hf).mpr
  rw [show p-2 = (p-3).succ by omega, Nat.pow_succ, Nat.mul_mod, (zero_status hf).mp zero]
  simp

/-- All three character values are classified, including the zero case.
    The integer capacity R need not coincide with the active radix B^n. -/
theorem legendre_exact (hp : Prime p) (h4 : p%4=3)
    (hf : (1+f*p)%B=0) (capacity : p ≤ R)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out)
    (schedule : value 0 bits = (p-1)/2) :
    let code := legCode R out (B^n%p) (encode (B^n) p a)
    (code=0 ↔ a%p=0) ∧ (code=1 ↔ a%p≠0 ∧ SquareClass a p) ∧
    (code = -1 ↔ a%p≠0 ∧ ¬ SquareClass a p) := by
  dsimp only
  rw [character_code hf (by omega) capacity trace schedule]
  by_cases zero : a%p=0
  · simp [eulerCode, zero]
  · have eq := euler_criterion hp h4 zero
    by_cases test : (a^((p-1)/2))%p=1
    · simp [eulerCode, zero, test, eq.mp test]
    · have ns : ¬ SquareClass a p := fun h => test (eq.mpr h)
      simp [eulerCode, zero, test, ns]

#print axioms power_residue
#print axioms euler_criterion
#print axioms inverse_nonzero
#print axioms inverse_zero
#print axioms legendre_exact
end Chord.C90.Limbs
