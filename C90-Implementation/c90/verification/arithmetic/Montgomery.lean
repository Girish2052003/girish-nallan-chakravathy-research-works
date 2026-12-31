import Std

/-! Natural-number model of the multiply-add scans and Montgomery step
    in field.c. It separates arithmetic from array and pointer semantics. -/
namespace Chord.C90.Montgomery

variable {B p t x y c d f : Nat}

/-- The carry and low digit fit in one word each, even at their maxima. -/
theorem digit_bound (hx : x < B) (hy : y < B) (hd : d < B) (hc : c < B) :
    x*y + d + c < B*B := by
  have hmax := Nat.mul_le_mul (show x ≤ B-1 by omega) (show y ≤ B-1 by omega)
  have e : B*B = (B-1)*(B-1) + (B-1) + B := by
    conv => lhs; lhs; rw [show B = (B-1).succ by omega]
    rw [Nat.succ_mul]
    conv => lhs; lhs; rhs; rw [show B = (B-1).succ by omega]
    rw [Nat.mul_succ]
  omega

theorem carry_bound (hx : x < B) (hy : y < B) (hd : d < B) (hc : c < B) :
    (x*y + d + c) / B < B :=
  (Nat.div_lt_iff_lt_mul (by omega : 0 < B)).mpr (digit_bound hx hy hd hc)

abbrev Row := List (Nat × Nat)

def digits (B : Nat) (get : Nat × Nat → Nat) : Row → Nat
  | [] => 0
  | a::r => get a + B * digits B get r

/-- Return the untruncated value of one inner loop, including its high carry. -/
def scan (B x : Nat) : Row → Nat → Nat
  | [], carry => carry
  | a::r, carry =>
    let z := x * a.1 + a.2 + carry
    z % B + B * scan B x r (z / B)

theorem scan_value (B x : Nat) (r : Row) (carry : Nat) :
    scan B x r carry = x * digits B Prod.fst r + digits B Prod.snd r + carry := by
  induction r generalizing carry with
  | nil => simp [scan, digits]
  | cons a r ih =>
    simp only [scan, digits, ih, Nat.mul_add]
    rw [Nat.mul_left_comm x B]
    have := Nat.mod_add_div (x*a.1+a.2+carry) B
    omega

def correction (B f t x y : Nat) : Nat := ((t+x*y) % B * f) % B
def numerator (B p f t x y : Nat) := t+x*y + correction B f t x y * p
def step (B p f t x y : Nat) := numerator B p f t x y / B

theorem cancellation (factor : (1+f*p)%B = 0) :
    numerator B p f t x y % B = 0 := by
  let z := t + x*y
  change (z + (z%B*f%B)*p)%B = 0
  calc
    _ = (z + z*f*p)%B := by
      rw [Nat.add_mod z, Nat.mod_mul_mod, Nat.mul_assoc, Nat.mod_mul_mod, ← Nat.mul_assoc z, ← Nat.add_mod]
    _ = (z*(1+f*p))%B := by rw [Nat.mul_add, Nat.mul_one, Nat.mul_assoc]
    _ = 0 := by rw [Nat.mul_mod, factor]; simp

theorem exact_step (factor : (1+f*p)%B = 0) :
    B * step B p f t x y = numerator B p f t x y :=
  Nat.mul_div_cancel' (Nat.dvd_iff_mod_eq_zero.mpr (cancellation factor))

theorem step_bound (ht : t < 2*p) (hx : x < B) (hy : y < p) :
    step B p f t x y < 2*p := by
  apply (Nat.div_lt_iff_lt_mul (by omega : 0 < B)).mpr
  have mx := Nat.mul_le_mul (Nat.succ_le_of_lt hx) (Nat.le_refl p)
  have mc := Nat.mul_le_mul (Nat.succ_le_of_lt
    (show correction B f t x y < B from Nat.mod_lt _ (by omega))) (Nat.le_refl p)
  rw [Nat.succ_mul] at mx mc
  have xy := Nat.mul_le_mul_left x (Nat.le_of_lt hy)
  rw [Nat.mul_assoc, Nat.mul_comm p B]
  unfold numerator
  omega

def number (B : Nat) : List Nat → Nat
  | [] => 0
  | x::xs => x + B * number B xs

def run (B p f y : Nat) : List Nat → Nat → Nat
  | [], t => t
  | x::xs, t => run B p f y xs (step B p f t x y)

/-- One outer iteration per digit, in little-endian order. -/
theorem run_value (xs : List Nat) (factor : (1+f*p)%B = 0)
    (ht : t < 2*p) (hy : y < p) (ok : ∀ i ∈ xs, i < B) :
    run B p f y xs t < 2*p ∧
    ∃ k, B^xs.length * run B p f y xs t = t + number B xs * y + k*p := by
  induction xs generalizing t with
  | nil => exact ⟨ht,0,by simp [number,run]⟩
  | cons x xs ih =>
    simp only [List.forall_mem_cons] at ok
    obtain ⟨bound,k,eq⟩ := ih (step_bound ht ok.1 hy) ok.2
    refine ⟨bound,correction B f t x y + B*k,?_⟩
    rw [List.length_cons, Nat.pow_succ, Nat.mul_comm _ B, Nat.mul_assoc, run, eq]
    rw [Nat.mul_add, Nat.mul_add, exact_step factor]
    simp only [number, numerator, Nat.add_mul, Nat.mul_assoc, Nat.add_assoc,
      Nat.add_left_comm, Nat.add_comm]

def reduce (p v : Nat) := if v < p then v else v-p

theorem canonical (xs : List Nat) (factor : (1+f*p)%B = 0)
    (hy : y < p) (ok : ∀ i ∈ xs, i < B) :
    let r := reduce p (run B p f y xs 0)
    r < p ∧ (B^xs.length * r)%p = (number B xs * y)%p := by
  obtain ⟨lt,k,eq⟩ := run_value xs factor (by omega : 0 < 2*p) hy ok
  have congr := congrArg (· % p) eq
  dsimp only at congr
  rw [Nat.zero_add, Nat.add_mul_mod_self_right] at congr
  simp only [reduce]
  split
  · exact ⟨by assumption,congr⟩
  · refine ⟨by omega,?_⟩
    conv at congr =>
      lhs; lhs; rhs
      rw [← Nat.sub_add_cancel (show p ≤ run B p f y xs 0 by omega)]
    rwa [Nat.mul_add, Nat.add_mul_mod_self_right] at congr

#print axioms digit_bound
#print axioms carry_bound
#print axioms scan_value
#print axioms cancellation
#print axioms exact_step
#print axioms step_bound
#print axioms run_value
#print axioms canonical
end Chord.C90.Montgomery
