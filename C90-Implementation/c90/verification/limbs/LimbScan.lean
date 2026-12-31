import Rows

/-! Digit-level add_words and sub_words. Arithmetic in the unsigned-long
    register wraps at U. A limb has radix B. The hypotheses permit U to
    be strictly larger than B², as with CH_SMALL on LP64. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def addColumn (U B a b c : Nat) : Nat × Nat :=
  let t := ((a+b)%U+c)%U
  (t%B,t/B)

def subColumn (U B a b c : Nat) : Nat × Nat :=
  let t := ((a+U-b)%U+U-c)%U
  (t%B,t/B%2)

def scan (column : Nat → Nat → Nat → Nat × Nat) :
    List Nat → List Nat → Nat → List Nat × Nat
  | a::xs, b::ys, c =>
    let d := column a b c
    let r := scan column xs ys d.2
    (d.1 :: r.1, r.2)
  | _, _, c => ([], c)

variable {U B a b c t : Nat} {xs ys : List Nat}

/-- LOW, >> CH_W and the borrow mask. -/
theorem bit_ops (t w : Nat) :
    t &&& (2^w-1) = t % 2^w ∧
    t >>> w = t / 2^w ∧
    (t >>> w) &&& 1 = t / 2^w % 2 := by
  refine ⟨Nat.and_two_pow_sub_one_eq_mod t w, Nat.shiftRight_eq_div_pow t w, ?_⟩
  rw [Nat.shiftRight_eq_div_pow]
  exact Nat.and_two_pow_sub_one_eq_mod (t / 2^w) 1

theorem add_column (hu : 2*B ≤ U) (ha : a<B) (hb : b<B) (hc : c<2) :
    let d := addColumn U B a b c
    d.1<B ∧ d.2<2 ∧ d.1+B*d.2=a+b+c := by
  dsimp only [addColumn]
  rw [Nat.mod_add_mod, Nat.mod_eq_of_lt (by omega : a+b+c<U)]
  refine ⟨Nat.mod_lt _ (by omega), ?_, Nat.mod_add_div _ _⟩
  exact (Nat.div_lt_iff_lt_mul (by omega : 0<B)).2 (by omega)

/-- Reducing the wrapped subtraction modulo 2B keeps the low limb and
    exactly one borrow bit. In particular this covers a=0, b=B-1, c=1. -/
theorem low_diff (hu : 2*B ≤ U) (du : B*2 ∣ U)
    (ha : a<B) (hb : b<B) (hc : c<2) :
    ((a+U-b)%U+U-c)%U%(B*2) = (a+B*2-b-c)%(B*2) := by
  rw [Nat.add_sub_assoc (by omega : c ≤ U), Nat.mod_add_mod,
      show a+U-b+(U-c) = a+U-b-c+U by omega, Nat.add_mod_right,
      Nat.mod_mod_of_dvd _ du]
  obtain ⟨k, hk⟩ := du
  cases k with
  | zero => simp at hk; omega
  | succ k =>
    rw [Nat.mul_succ] at hk
    rw [show a+U-b-c = (a+B*2-b-c)+B*2*k by omega, Nat.add_mul_mod_self_left]

theorem sub_column (hu : 2*B ≤ U) (du : B*2 ∣ U)
    (ha : a<B) (hb : b<B) (hc : c<2) :
    let d := subColumn U B a b c
    d.1<B ∧ d.2<2 ∧ a+B*d.2=b+c+d.1 := by
  let t := ((a+U-b)%U+U-c)%U
  have hd : t%B<B := Nat.mod_lt _ (by omega)
  have hc' : t/B%2<2 := Nat.mod_lt _ (by omega)
  refine ⟨hd,hc',?_⟩
  change a+B*(t/B%2)=b+c+t%B
  have low : t%B+B*(t/B%2)=(a+B*2-b-c)%(B*2) := by
    rw [← Nat.mod_mul]
    exact low_diff hu du ha hb hc
  by_cases h : b+c≤a
  · rw [show a+B*2-b-c = (a-b-c)+B*2 by omega, Nat.add_mod_right,
        Nat.mod_eq_of_lt (by omega : a-b-c<B*2)] at low
    rcases Nat.mod_two_eq_zero_or_one (t/B) with hh|hh <;>
      rw [hh] at low ⊢ <;> simp only [Nat.mul_zero, Nat.mul_one] at low ⊢ <;> omega
  · rw [Nat.mod_eq_of_lt (by omega : a+B*2-b-c < B*2)] at low
    rcases Nat.mod_two_eq_zero_or_one (t/B) with hh|hh <;>
      rw [hh] at low ⊢ <;> simp only [Nat.mul_zero, Nat.mul_one] at low ⊢ <;> omega

theorem scan_plus (hu : 2*B ≤ U) (hx : good B xs) (hy : good B ys)
    (size : xs.length=ys.length) (hc : c<2) :
    let r := scan (addColumn U B) xs ys c
    r.1.length = xs.length ∧ good B r.1 ∧ r.2<2 ∧
    number B r.1 + B^xs.length*r.2 = number B xs + number B ys + c := by
  induction xs generalizing ys c with
  | nil =>
    have : ys=[] := by simpa using size.symm
    subst ys
    simp [scan, good, number, hc]
  | cons a xs ih =>
    cases ys with
    | nil => simp at size
    | cons b ys =>
      simp only [good, List.forall_mem_cons] at hx hy
      simp only [List.length_cons, Nat.succ.injEq] at size
      have step := add_column hu hx.1 hy.1 hc
      have rest := ih hx.2 hy.2 size step.2.1
      dsimp only [scan] at rest ⊢
      refine ⟨by simp [rest.1], ?_, rest.2.2.1, ?_⟩
      · simp only [good,List.forall_mem_cons]
        exact ⟨step.1,rest.2.1⟩
      · rw [number, List.length_cons, Nat.pow_succ, Nat.mul_comm (B^xs.length) B,
            Nat.mul_assoc B (B^xs.length), Nat.add_assoc, ← Nat.mul_add, rest.2.2.2,
            number, number]
        simp only [Nat.mul_add]
        have := step.2.2
        omega

theorem scan_minus (hu : 2*B ≤ U) (du : B*2 ∣ U) (hx : good B xs) (hy : good B ys)
    (size : xs.length=ys.length) (hc : c<2) :
    let r := scan (subColumn U B) xs ys c
    r.1.length = xs.length ∧ good B r.1 ∧ r.2<2 ∧
    number B xs + B^xs.length*r.2 = number B ys + c + number B r.1 := by
  induction xs generalizing ys c with
  | nil =>
    have : ys=[] := by simpa using size.symm
    subst ys
    simp [scan, good, number, hc]
  | cons a xs ih =>
    cases ys with
    | nil => simp at size
    | cons b ys =>
      simp only [good, List.forall_mem_cons] at hx hy
      simp only [List.length_cons, Nat.succ.injEq] at size
      have step := sub_column hu du hx.1 hy.1 hc
      have rest := ih hx.2 hy.2 size step.2.1
      dsimp only [scan] at rest ⊢
      refine ⟨by simp [rest.1], ?_, rest.2.2.1, ?_⟩
      · simp only [good,List.forall_mem_cons]
        exact ⟨step.1,rest.2.1⟩
      · rw [number, List.length_cons, Nat.pow_succ, Nat.mul_comm (B^xs.length) B,
            Nat.mul_assoc B (B^xs.length), Nat.add_assoc, ← Nat.mul_add, rest.2.2.2,
            number, number]
        simp only [Nat.mul_add]
        have := step.2.2
        omega

theorem scan_plus_packed (hu : 2*B ≤ U) (hx : good B xs) (hy : good B ys)
    (size : xs.length=ys.length) :
    let r := scan (addColumn U B) xs ys 0
    number B r.1 = packedPlus (B^xs.length) (number B xs) (number B ys) ∧
    r.2 = (number B xs + number B ys) / B^xs.length := by
  let r := scan (addColumn U B) xs ys 0
  have work := scan_plus hu hx hy size (show 0<2 by decide)
  have low : number B r.1 < B^xs.length := by
    have := digits_bound work.2.1
    rwa [work.1] at this
  have eq : number B r.1 + B^xs.length*r.2 = number B xs + number B ys := work.2.2.2
  dsimp only [packedPlus]
  rw [← eq, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt low,
      Nat.add_mul_div_left _ _ (by omega : 0<B^xs.length), Nat.div_eq_of_lt low,
      Nat.zero_add]
  exact ⟨rfl,rfl⟩

theorem scan_minus_packed (hu : 2*B ≤ U) (du : B*2 ∣ U)
    (hx : good B xs) (hy : good B ys) (size : xs.length=ys.length) :
    let r := scan (subColumn U B) xs ys 0
    number B r.1 = packedMinus (B^xs.length) (number B xs) (number B ys) ∧
    r.2 = if number B xs < number B ys then 1 else 0 := by
  let r := scan (subColumn U B) xs ys 0
  have work := scan_minus hu du hx hy size (show 0<2 by decide)
  have low : number B r.1 < B^xs.length := by
    have := digits_bound work.2.1
    rwa [work.1] at this
  have eq : number B xs + B^xs.length*r.2 = number B ys + number B r.1 := work.2.2.2
  have lt : r.2 < 2 := work.2.2.1
  have right := digits_bound hy
  rw [← size] at right
  change number B r.1 = _ ∧ r.2 = _
  rcases (show r.2=0 ∨ r.2=1 by omega) with hh|hh
  · rw [hh,Nat.mul_zero] at eq
    rw [if_neg (by omega : ¬ number B xs < number B ys),
        no_borrow (digits_bound hx) (by omega)]
    exact ⟨by omega,hh⟩
  · rw [hh,Nat.mul_one] at eq
    rw [if_pos (by omega : number B xs < number B ys),
        with_borrow right (by omega)]
    exact ⟨by omega,hh⟩

#print axioms bit_ops
#print axioms add_column
#print axioms low_diff
#print axioms sub_column
#print axioms scan_plus
#print axioms scan_minus
#print axioms scan_plus_packed
#print axioms scan_minus_packed
end Chord.C90.Limbs
