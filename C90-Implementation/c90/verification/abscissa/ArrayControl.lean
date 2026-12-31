import ArrayProfiles

/-! Derive the Legendre schedule again using the order array, full
    capacity division, borrow scan, bit count and descending reads.
    This route does not read the schedule string stored in the profile. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords

variable {h : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {xs : Digits} {a : ℕ} {x : R h}

def legExponent (c : FieldCtx h) (qs : List ℕ) :=
  isub c (divide c.U c.B 2 (order c qs)).1 (scalarOne c)

def exponentBits (c : FieldCtx h) (xs : Digits) :=
  Words.descending (Words.get (width c) xs) (Words.bits (width c) xs)

theorem exponent_exact (fac : Factors c qs) :
    Chord.C90.ZWords.Words c (legExponent c qs) h := by
  have two : 2 < c.B := lt_trans (by decide : 2<4) c.width.word
  have ord := order_exact fac
  have step := div_exact c.width.full two (by decide) ord.limbs
  have val := (div_value c.width.full two (by decide) ord.limbs).1
  have half : Chord.C90.ZWords.Words c (divide c.U c.B 2 (order c qs)).1 (h+1) :=
    ⟨step.1.trans ord.size,step.2.1,by rw [val,ord.val]; omega⟩
  exact words_sub half (scalar_one c) (by omega)

theorem value_index (tail : List Bool) (a : ℕ) : value a tail = index a tail := by
  induction tail generalizing a with
  | nil => rfl
  | cons b tail ih =>
    cases b <;> simp only [value,index,ih,Bool.toNat_false,Bool.toNat_true,Nat.add_zero]

theorem exponent_bits (wx : Chord.C90.ZWords.Words c xs a) :
    value 0 (exponentBits c xs) = a := by
  have w := width_exact c
  have ok := wx.limbs
  have eq := wx.val
  rw [w.2] at ok eq
  have get : Words.get (width c) xs = Words.digit a := by
    rw [← eq]
    exact funext (Words.get_exact w.1 ok)
  rw [exponentBits,get,value_index,Words.index_read,Nat.zero_mul,Nat.zero_add,
      Words.count_exact ok,eq]
  rcases Words.word_bounds a with ⟨rfl,z⟩|⟨j,e,_,lt⟩
  · simp
  · rw [e,Nat.mod_eq_of_lt lt]

theorem rebuilt (fac : Factors c qs) :
    Profile c.B c.n c.cap c.f (2*h+1) c.one c.rr
      (showBits (descending (2*h+1-2) (2*h+1)))
      (showBits (exponentBits c (legExponent c qs))) := by
  apply profile_laws c.spec.prime c.spec.layout
  · rw [bit_roundtrip,descending_value,Nat.zero_mul,Nat.zero_add]
    exact Nat.mod_eq_of_lt (lt_of_le_of_lt (Nat.sub_le _ _) (Nat.lt_two_pow_self))
  · rw [bit_roundtrip,exponent_bits (exponent_exact fac)]
    omega

def power (k : Constants c) (qs : List ℕ) (xs : Digits) :=
  digitPower c.U c.B c.f c.ps xs (exponentBits c (legExponent c qs)) k.unit

def legendre (k : Constants c) (qs : List ℕ) (xs : Digits) : ℤ :=
  let z := isub c (padded c.cap (power k qs xs)) (padded c.cap k.unit)
  2 * (zeroBit c z : ℤ) - 1 + (zeroBit c (padded c.cap xs) : ℤ)

theorem symbol_code (k : Constants c) (qs : List ℕ) (rx : Represents c xs x) :
    legendre k qs xs = digitLeg c.U c.B c.cap c.f c.ps k.unit xs
      (showBits (exponentBits c (legExponent c qs))) := by
  have out := (digit_execution c.width c.spec c.hp c.len c.pm rx.1 k.active
    (exponentBits c (legExponent c qs))).1
  have b := words_pad (c:=c) rx.1.limbs rx.1.size rfl
  have u := words_pad (c:=c) k.active.limbs k.active.size rfl
  have v := words_pad (c:=c) out.limbs out.size rfl
  have g := (scan_minus c.width.twice c.width.cut v.limbs u.limbs
    (v.size.trans u.size.symm) (show 0<2 by decide)).2.1
  simp only [legendre,power,isub,digitLeg,bit_roundtrip,zero_bit c g,zero_bit c b.limbs,b.val]
  split <;> split <;> rfl

theorem symbol_exact (k : Constants c) (fac : Factors c qs) (rx : Represents c xs x) :
    legendre k qs xs = -1 ↔ x.val%(2*h+1) ≠ 0 ∧ ¬SquareClass x.val (2*h+1) := by
  rw [symbol_code k qs rx]
  exact (character_digits c.width (rebuilt fac) c.hp c.len c.pm
    rx.1 k.active (encoding_eq rx) k.val).2.2

theorem gate_rebuilt (k : Constants c) (fac : Factors c qs) (rx : Represents c xs x) :
    legendre k qs (discriminant k xs) = -1 ↔ gate k xs = -1 := by
  have r := disc_exact k rx
  rw [symbol_exact k fac r]
  exact (character_digits c.width c.spec c.hp c.len c.pm
    r.1 k.active (encoding_eq r) k.val).2.2.symm

#print axioms exponent_exact
#print axioms value_index
#print axioms exponent_bits
#print axioms rebuilt
#print axioms symbol_code
#print axioms symbol_exact
#print axioms gate_rebuilt
end Chord.Abscissa.Array
