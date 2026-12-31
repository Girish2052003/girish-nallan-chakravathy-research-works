import Product

namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def encode (R p x : Nat) := (R*x)%p
def law (R p x y r : Nat) := r<p ∧ (R*r)%p = (x*y)%p

variable {B f p x y n a b r : Nat}

/-- The checked Montgomery factor gives an explicit inverse for one
    radix factor, without assuming p is prime. -/
theorem cancel_digit (factor : (1+f*p)%B=0)
    (h : (B*x)%p=(B*y)%p) : x%p = y%p := by
  let k := (1+f*p)/B
  have inv : B*k = 1+f*p := Nat.mul_div_cancel' (Nat.dvd_iff_mod_eq_zero.mpr factor)
  have both := congrArg (fun z => z*k%p) h
  simp only [Nat.mod_mul_mod] at both
  rw [Nat.mul_right_comm B x, Nat.mul_right_comm B y, inv, Nat.add_mul,
      Nat.add_mul, Nat.one_mul, Nat.one_mul, Nat.mul_right_comm f p,
      Nat.mul_right_comm f p, Nat.add_mul_mod_self_right, Nat.add_mul_mod_self_right] at both
  exact both

theorem cancel_radix (factor : (1+f*p)%B=0)
    (h : (B^n*x)%p=(B^n*y)%p) : x%p = y%p := by
  induction n with
  | zero => simpa using h
  | succ n ih =>
    rw [radix_succ, Nat.mul_assoc, Nat.mul_assoc] at h
    exact ih (cancel_digit factor h)

theorem unique (factor : (1+f*p)%B=0) (e : law (B^n) p x y r)
    (target : (x*y)%p=(B^n*a)%p) : r = a%p := by
  have result := cancel_radix factor (e.2.trans target)
  rwa [Nat.mod_eq_of_lt e.1] at result

/-- ch_mont uses the context's R² mod p. -/
theorem mont (factor : (1+f*p)%B=0)
    (e : law (B^n) p a ((B^n*B^n)%p) r) : r = encode (B^n) p a := by
  apply unique factor e
  rw [Nat.mul_mod_mod]
  congr 1
  ac_rfl

/-- ch_norm multiplies by the ordinary integer one. -/
theorem norm (factor : (1+f*p)%B=0)
    (e : law (B^n) p (encode (B^n) p a) 1 r) : r = a%p := by
  apply unique factor e
  simp [encode]

theorem mul_encoded (factor : (1+f*p)%B=0)
    (e : law (B^n) p (encode (B^n) p a) (encode (B^n) p b) r) :
    r = encode (B^n) p (a*b) := by
  apply unique factor e
  unfold encode
  rw [Nat.mod_mul_mod, Nat.mul_mod_mod]
  congr 1
  ac_rfl

theorem square_encoded (factor : (1+f*p)%B=0)
    (e : law (B^n) p (encode (B^n) p a) (encode (B^n) p a) r) :
    r = encode (B^n) p (a^2) := by
  rw [Nat.pow_two]
  exact mul_encoded factor e

/-- Direct digit-level theorem for two encoded inputs. -/
theorem product_encoded {U : Nat} {ps xs ys : List Nat}
    (hu : B*B ≤ U) (hf : f<B)
    (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (pl : ps.length=n+1) (xl : xs.length=n+1) (yl : ys.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1)) (pos : 0 < number B ps)
    (factor : (1+f*number B ps)%B=0)
    (ax : number B xs = encode (B^(n+1)) (number B ps) a)
    (byy : number B ys = encode (B^(n+1)) (number B ps) b) :
    product U B f ps xs ys = encode (B^(n+1)) (number B ps) (a*b) := by
  have yb : number B ys < number B ps := by rw [byy]; exact Nat.mod_lt _ pos
  have h := product_exact hu hf hp hx hy pl xl yl room factor yb
  dsimp only at h
  rw [ax, byy] at h
  exact mul_encoded factor h

#print axioms cancel_digit
#print axioms cancel_radix
#print axioms unique
#print axioms mont
#print axioms norm
#print axioms mul_encoded
#print axioms square_encoded
#print axioms product_encoded
end Chord.C90.Limbs
