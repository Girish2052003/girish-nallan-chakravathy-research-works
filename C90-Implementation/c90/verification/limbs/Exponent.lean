import Encoding

namespace Chord.C90.Limbs

def readBits (s : String) : List Bool := s.toList.map (· == '1')

def value : Nat → List Bool → Nat
  | start, [] => start
  | start, false::bs => value (start*2) bs
  | start, true::bs => value (start*2+1) bs

/-- Each multiplication is constrained by the canonical result and the
    Montgomery congruence. A square is multiplication with equal inputs. -/
inductive Execution (R p base : Nat) : Nat → List Bool → Nat → Prop
  | done (state : Nat) : Execution R p base state [] state
  | zero {state squared out bits}
      (sq : law R p state state squared)
      (next : Execution R p base squared bits out) :
      Execution R p base state (false::bits) out
  | one {state squared updated out bits}
      (sq : law R p state state squared) (mul : law R p squared base updated)
      (next : Execution R p base updated bits out) :
      Execution R p base state (true::bits) out

variable {B f p n a b k state out check R y : Nat} {bits : List Bool}

theorem scan_exact (hf : (1+f*p)%B=0)
    (trace : Execution (B^n) p (encode (B^n) p a) state bits out)
    (start : state = encode (B^n) p (a^k)) :
    out = encode (B^n) p (a^(value k bits)) := by
  induction trace generalizing k with
  | done => exact start
  | zero sq _ ih =>
    rw [start] at sq
    have square := square_encoded hf sq
    rw [← Nat.pow_mul] at square
    exact ih square
  | one sq mul _ ih =>
    rw [start] at sq
    rw [square_encoded hf sq] at mul
    have next := mul_encoded hf mul
    rw [← Nat.pow_mul, ← Nat.pow_succ] at next
    exact ih next

theorem power_exact (hf : (1+f*p)%B=0)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out) :
    out = encode (B^n) p (a^(value 0 bits)) :=
  scan_exact hf trace (by simp [encode])

theorem encode_eq (hf : (1+f*p)%B=0) :
    encode (B^n) p a = encode (B^n) p b ↔ a%p=b%p := by
  constructor
  · exact cancel_radix hf
  · intro eq
    unfold encode
    rw [← Nat.mul_mod_mod, eq, Nat.mul_mod_mod]

theorem zero_status (hf : (1+f*p)%B=0) :
    encode (B^n) p a = 0 ↔ a%p=0 := by
  simpa [encode] using (encode_eq (a:=a) (b:=0) (n:=n) hf)

/-- The inverse status bit is separate from the field equation. Fermat's
    identity supplies the arithmetic premise for nonzero field elements. -/
theorem inverse_product (hf : (1+f*p)%B=0) (hp : 2 ≤ p)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out)
    (schedule : value 0 bits = p-2) (fermat : a^(p-1)%p = 1)
    (back : law (B^n) p (encode (B^n) p a) out check) :
    check = B^n%p := by
  rw [power_exact hf trace, schedule] at back
  rw [mul_encoded hf back, Nat.mul_comm a, ← Nat.pow_succ,
      show (p-2).succ = p-1 by omega, encode, ← Nat.mul_mod_mod, fermat, Nat.mul_one]

theorem sub_zero_iff (ha : a<R) (hb : b<R) :
    packedMinus R a b = 0 ↔ a=b := by
  by_cases h : a<b
  · rw [with_borrow hb h]; omega
  · rw [no_borrow ha (by omega)]; omega

/-- Exact integer represented by the return expression in ch_leg. -/
def legCode (capacity state one base : Nat) : Int :=
  2 * (if packedMinus capacity state one = 0 then 1 else 0) - 1 +
    (if base = 0 then 1 else 0)

def eulerCode (a p : Nat) : Int :=
  if a%p=0 then 0 else if a^((p-1)/2)%p = 1 then 1 else -1

theorem character_code (hf : (1+f*p)%B=0) (hp : 3 ≤ p) (capacity : p ≤ R)
    (trace : Execution (B^n) p (encode (B^n) p a) (B^n%p) bits out)
    (schedule : value 0 bits = (p-1)/2) :
    legCode R out (B^n%p) (encode (B^n) p a) = eulerCode a p := by
  have pos : 0 < p := by omega
  have one : B^n%p = encode (B^n) p 1 := by simp [encode]
  have ltOut : out < R := by
    rw [power_exact hf trace]
    exact Nat.lt_of_lt_of_le (Nat.mod_lt _ pos) capacity
  have ltOne : B^n%p < R := Nat.lt_of_lt_of_le (Nat.mod_lt _ pos) capacity
  have test : packedMinus R out (B^n%p) = 0 ↔ a^((p-1)/2)%p = 1 := by
    rw [sub_zero_iff ltOut ltOne, power_exact hf trace, schedule, one, encode_eq hf,
        Nat.mod_eq_of_lt (by omega : 1<p)]
  simp only [legCode, eulerCode, test, zero_status hf]
  by_cases hz : a%p=0
  · have eq : a^((p-1)/2)%p=0 := by
      rw [show (p-1)/2 = (((p-1)/2)-1).succ by omega, Nat.pow_succ,
          Nat.mul_mod, hz]
      simp
    simp [hz, eq]
  · simp [hz]
    split <;> decide

#print axioms scan_exact
#print axioms power_exact
#print axioms encode_eq
#print axioms zero_status
#print axioms inverse_product
#print axioms sub_zero_iff
#print axioms character_code
end Chord.C90.Limbs
