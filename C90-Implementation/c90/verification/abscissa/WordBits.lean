import Rows

/-! Functional semantics of ch_bits and ch_at on little-endian arrays.
    The input width is the number of bits in one limb. -/
namespace Chord.Abscissa.Words
open Chord.C90.Limbs Chord.C90.Montgomery

def wordBits (a : Nat) :=
  if h : a = 0 then 0 else wordBits (a >>> 1) + 1
termination_by a
decreasing_by
  rw [Nat.shiftRight_eq_div_pow,Nat.pow_one]
  exact Nat.div_lt_self (Nat.pos_of_ne_zero h) (by decide)

def bits (b : Nat) : List Nat → Nat
  | [] => 0
  | a::xs =>
    let k := bits b xs
    if k = 0 then wordBits a else k+b

def get (b : Nat) (xs : List Nat) (i : Nat) :=
  if xs.length*b ≤ i then false
  else decide (((xs[i/b]?.getD 0 >>> (i%b)) &&& 1) = 1)

def Fits (x k : Nat) := (x = 0 ∧ k = 0) ∨ ∃ j, k = j+1 ∧ 2^j ≤ x ∧ x < 2^(j+1)

theorem word_bounds (a : Nat) : Fits a (wordBits a) := by
  induction a using Nat.strongRecOn with
  | ind a ih =>
    rw [wordBits]
    by_cases zero : a = 0
    · exact Or.inl ⟨zero,if_pos zero⟩
    rw [dif_neg zero,Nat.shiftRight_eq_div_pow,Nat.pow_one]
    have small := Nat.div_lt_self (Nat.pos_of_ne_zero zero) (by decide : 1 < 2)
    right
    rcases ih _ small with ⟨h,k⟩|⟨j,e,lo,hi⟩
    · exact ⟨0,by omega,by omega,by omega⟩
    · refine ⟨j+1,by omega,?_,?_⟩
      · rw [Nat.pow_succ]; omega
      · rw [Nat.pow_succ]; omega

variable {b : Nat} {xs : List Nat}

theorem bit_bounds (ok : good (2^b) xs) : Fits (number (2^b) xs) (bits b xs) := by
  induction xs with
  | nil => exact Or.inl ⟨rfl,rfl⟩
  | cons a xs ih =>
    simp only [good,List.forall_mem_cons] at ok
    rw [number,bits]
    rcases ih ok.2 with ⟨zero,no⟩|⟨j,e,lo,hi⟩
    · rw [if_pos no,zero,Nat.mul_zero,Nat.add_zero]
      exact word_bounds a
    · rw [if_neg (by omega : bits b xs ≠ 0)]
      refine Or.inr ⟨b+j,by omega,?_,?_⟩
      · rw [Nat.pow_add]
        exact Nat.le_trans (Nat.mul_le_mul_left _ lo) (Nat.le_add_left _ _)
      · rw [Nat.add_assoc,Nat.pow_add]
        have h := Nat.mul_le_mul_left (2^b) hi
        rw [Nat.mul_succ] at h
        have := ok.1
        omega

theorem bit_capacity (ok : good (2^b) xs) : bits b xs ≤ xs.length*b := by
  rcases bit_bounds ok with ⟨_,h⟩|⟨j,e,lo,_⟩
  · omega
  by_cases miss : bits b xs ≤ xs.length*b
  · exact miss
  have cap := digits_bound ok
  rw [← Nat.pow_mul,Nat.mul_comm b xs.length] at cap
  have h : xs.length*b ≤ j := by omega
  exact False.elim ((Nat.not_le_of_lt cap) (Nat.le_trans (Nat.pow_le_pow_right (by decide) h) lo))

theorem word_read (ok : good (2^b) xs) (j : Nat) :
    xs[j]?.getD 0 = number (2^b) xs / (2^b)^j % 2^b := by
  have pos : 0 < 2^b := Nat.pow_pos (by decide)
  induction xs generalizing j with
  | nil => simp [number]
  | cons a xs ih =>
    simp only [good,List.forall_mem_cons] at ok
    cases j with
    | zero =>
      simp [number,Nat.add_mul_mod_self_left,Nat.mod_eq_of_lt ok.1]
    | succ k =>
      rw [List.getElem?_cons_succ,ih ok.2,number,Nat.pow_succ,Nat.mul_comm _ (2^b),
        ← Nat.div_div_eq_div_mul,Nat.add_mul_div_left _ _ pos,Nat.div_eq_of_lt ok.1,
        Nat.zero_add]

theorem get_exact (width : 0 < b) (ok : good (2^b) xs) (i : Nat) :
    get b xs i = decide (number (2^b) xs / 2^i % 2 = 1) := by
  unfold get
  split
  · rename_i large
    have cap := digits_bound ok
    rw [← Nat.pow_mul,Nat.mul_comm b xs.length] at cap
    have lt := Nat.lt_of_lt_of_le cap (Nat.pow_le_pow_right (by decide) large)
    rw [Nat.div_eq_of_lt lt,Nat.zero_mod]
    rfl
  · rw [word_read ok,Nat.and_one_is_mod,Nat.shiftRight_eq_div_pow]
    have rem := Nat.mod_lt i width
    have splitb : 2^b = 2^(i%b)*2^(b-i%b) := by
      rw [← Nat.pow_add,Nat.add_sub_of_le (Nat.le_of_lt rem)]
    have even : 2 ∣ 2^(b-i%b) := by
      rw [show b-i%b=(b-i%b-1)+1 by omega,Nat.pow_succ]
      exact Nat.dvd_mul_left _ _
    have trim (v : Nat) : v % 2^b / 2^(i%b) % 2 = v / 2^(i%b) % 2 := by
      rw [splitb,Nat.mod_mul_right_div_self,Nat.mod_mod_of_dvd _ even]
    rw [trim,Nat.div_div_eq_div_mul,← Nat.pow_mul,← Nat.pow_add,Nat.div_add_mod]

#print axioms word_bounds
#print axioms bit_bounds
#print axioms bit_capacity
#print axioms word_read
#print axioms get_exact
end Chord.Abscissa.Words
