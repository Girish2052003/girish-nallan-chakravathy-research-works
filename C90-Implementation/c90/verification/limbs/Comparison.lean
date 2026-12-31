import Schoolbook

/-! The two descending comparisons after the full square in ch_bound. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def highNonzero : List Nat → Bool
  | [] => false
  | d::ds => if highNonzero ds then true else decide (d≠0)

def orderDigits (a b : Nat) : Option Bool :=
  if a=b then none else some (decide (a>b))

def compareHigh : List Nat → List Nat → Option Bool
  | a::xs, b::ys =>
    match compareHigh xs ys with
    | none => orderDigits a b
    | some v => some v
  | _, _ => none

def exceeds (s target : List Nat) : Bool :=
  if highNonzero (s.drop target.length) then true
  else (compareHigh (s.take target.length) target).getD false

def boundTest (U B : Nat) (xs ps : List Nat) :=
  exceeds (square U B xs) (scale U B 4 ps 0).1

variable {U B a b x y : Nat} {xs ys s : List Nat}

theorem high_exact (hb : 0<B) (xs : List Nat) :
    highNonzero xs = true ↔ number B xs ≠ 0 := by
  induction xs with
  | nil => simp [highNonzero,number]
  | cons d ds ih =>
    cases h : highNonzero ds with
    | false =>
      rw [h] at ih
      have z : number B ds=0 := by simpa using ih
      simp [highNonzero,number,h,z]
    | true =>
      have nz := ih.mp h
      have pos := Nat.mul_pos hb (Nat.pos_of_ne_zero nz)
      simp [highNonzero,number,h]
      omega

theorem order_step (ha : a<B) (hb : b<B) :
    (match orderDigits x y with
    | none => orderDigits a b
    | some v => some v) = orderDigits (a+B*x) (b+B*y) := by
  by_cases eq : x=y
  · subst y
    simp [orderDigits]
  · have ne : a+B*x ≠ b+B*y := by
      intro h
      have : a=b := by
        have this : (a+B*x)%B=(b+B*y)%B := congrArg (·%B) h
        rwa [Nat.add_mul_mod_self_left, Nat.add_mul_mod_self_left,
            Nat.mod_eq_of_lt ha, Nat.mod_eq_of_lt hb] at this
      subst b
      exact eq (Nat.eq_of_mul_eq_mul_left (by omega : 0<B) (Nat.add_left_cancel h))
    have iff : x>y ↔ a+B*x>b+B*y := by
      constructor
      · intro h
        have hh := Nat.mul_le_mul_left B h
        rw [Nat.mul_succ] at hh
        omega
      · intro h
        by_cases bad : x>y
        · exact bad
        have hh := Nat.mul_le_mul_left B (show x+1≤y by omega)
        rw [Nat.mul_succ] at hh
        omega
    simp [orderDigits,eq,ne,iff]

theorem compare_high_exact (hx : good B xs) (hy : good B ys) (len : xs.length=ys.length) :
    compareHigh xs ys = orderDigits (number B xs) (number B ys) := by
  induction xs generalizing ys with
  | nil =>
    have : ys=[] := by simpa using len.symm
    subst ys
    simp [compareHigh,orderDigits,number]
  | cons a xs ih =>
    cases ys with
    | nil => simp at len
    | cons b ys =>
      simp only [good,List.forall_mem_cons] at hx hy
      simp only [List.length_cons,Nat.succ.injEq] at len
      rw [compareHigh, ih hx.2 hy.2 len, number, number]
      exact order_step hx.1 hy.1

theorem append_digits (xs ys : List Nat) (B : Nat) :
    number B (xs++ys) = number B xs+B^xs.length*number B ys := by
  induction xs with
  | nil => simp [number]
  | cons d ds ih =>
    rw [List.cons_append,number,ih,number,List.length_cons,radix_succ,Nat.mul_assoc B,
        Nat.mul_add,Nat.add_assoc]

theorem exceeds_correct (hb : 0<B) (hs : good B s) (hy : good B ys)
    (len : ys.length ≤ s.length) :
    exceeds s ys = true ↔ number B s > number B ys := by
  let lo := s.take ys.length
  let hi := s.drop ys.length
  have ll : lo.length = ys.length := by simpa [lo] using Nat.min_eq_left len
  have lg : good B lo := by
    intro d mem
    exact hs d (List.mem_of_mem_take mem)
  have val : number B s = number B lo+B^ys.length*number B hi := by
    have := append_digits lo hi B
    rw [ll] at this
    exact (congrArg (number B) (List.take_append_drop ys.length s)).symm.trans this
  change (if highNonzero hi then true else (compareHigh lo ys).getD false) = true ↔ _
  rw [val]
  cases h : highNonzero hi with
  | true =>
    have nz := (high_exact hb hi).mp h
    have le := Nat.mul_le_mul_left (B^ys.length) (show 1≤number B hi by omega)
    rw [Nat.mul_one] at le
    have small := digits_bound hy
    simp
    omega
  | false =>
    have zz : number B hi=0 := by
      have := high_exact hb hi
      rw [h] at this
      simpa using this
    rw [zz, Nat.mul_zero,Nat.add_zero,compare_high_exact lg hy ll]
    simp [orderDigits]
    split <;> simp_all <;> omega

theorem bound_exact (hu : B*B≤U) (hb : 4<B) (hx : good B xs) (hp : good B ys)
    (size : xs.length=ys.length) (room : 4*number B ys<B^ys.length) :
    boundTest U B xs ys = true ↔ number B xs * number B xs > 4*number B ys := by
  have sq := square_exact hu (show 0<B by omega) hx
  have scaled := scale_mod hu hb hp
  have cmp := exceeds_correct (show 0<B by omega) sq.2.1 scaled.2.1
    (by rw [sq.1, scaled.1, size]; omega)
  rw [sq.2.2,scaled.2.2,Nat.mod_eq_of_lt room] at cmp
  exact cmp

#print axioms high_exact
#print axioms order_step
#print axioms compare_high_exact
#print axioms append_digits
#print axioms exceeds_correct
#print axioms bound_exact
end Chord.C90.Limbs
