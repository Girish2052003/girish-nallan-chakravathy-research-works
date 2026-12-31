import ArraySource
import Sequence

/-! Digit-level operations for the private evaluator. Scalars use the full
    capacity. Each field operation uses active limbs and zero padding. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
open Chord.C90.Schedule

variable {h : ℕ} {c : FieldCtx h} {xs ys : Digits} {x y : R h}

def ULong (c : FieldCtx h) := c.U = 2^32 ∨ c.U = 2^64

def selectWord (U : ℕ) (b : Bool) (x y : ℕ) :=
  let mask := (U - (b.toNat % 2)) % U
  x ^^^ ((x ^^^ y) &&& mask)

theorem word_select {w x y : ℕ} (pos : 0 < w) (a : x < 2^w) (d : y < 2^w) (b : Bool) :
    selectWord (2^w) b x y = if b then y else x := by
  cases b
  · simp [selectWord]
  · have bound : 1 < 2^w := Nat.one_lt_two_pow pos.ne'
    have low : (2^w - 1) % 2^w = 2^w - 1 := Nat.mod_eq_of_lt (by omega)
    simp only [selectWord,Bool.toNat_true,show (1:ℕ)%2 = 1 by decide,low,
      Nat.and_two_pow_sub_one_of_lt_two_pow (Nat.xor_lt_two_pow a d),
      ← Nat.xor_assoc,Nat.xor_self,Nat.zero_xor,if_true]

theorem select_scan {w : ℕ} (pos : 0 < w) (lt : c.B ≤ 2^w)
    (a : good c.B xs) (d : good c.B ys) (eq : xs.length = ys.length) (b : Bool) :
    List.zipWith (selectWord (2^w) b) xs ys = if b then ys else xs := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all
  | cons x xs ih =>
    cases ys with
    | nil => simp at eq
    | cons y ys =>
      simp only [good,List.forall_mem_cons] at a d
      have head := word_select pos (lt_of_lt_of_le a.1 lt) (lt_of_lt_of_le d.1 lt) b
      have tail := ih a.2 d.2 (by simpa using eq)
      rw [List.zipWith_cons_cons,head,tail]
      cases b <;> rfl

def pick (c : FieldCtx h) (xs ys : Digits) (b : Bool) :=
  (List.zipWith (selectWord c.U b) (padded c.cap xs) (padded c.cap ys)).take c.n

theorem pick_eq (u : ULong c) (a : Represents c xs x) (d : Represents c ys y) (b : Bool) :
    pick c xs ys b = if b then ys else xs := by
  have v := words_pad (c:=c) a.1.limbs a.1.size rfl
  have w := words_pad (c:=c) d.1.limbs d.1.size rfl
  obtain ⟨i,pos,e⟩ : ∃ i : ℕ, 0 < i ∧ c.U=2^i := by
    rcases u with h|h
    · exact ⟨32,by decide,h⟩
    · exact ⟨64,by decide,h⟩
  have bound : c.B ≤ 2^i := by rw [← e]; have := c.width.twice; omega
  rw [pick,e,select_scan pos bound v.limbs w.limbs (v.size.trans w.size.symm)]
  cases b
  · simp [padded,← a.1.size]
  · simp [padded,← d.1.size]

theorem pick_exact (u : ULong c) (a : Represents c xs x) (d : Represents c ys y)
    (b : Bool) : Represents c (pick c xs ys b) (if b then y else x) := by
  rw [pick_eq u a d]
  cases b
  · exact a
  · exact d

def negBit (c : FieldCtx h) (e : ℤ) := ((e % c.U) / 32768) % 2

theorem sign_cast (u : ULong c) (e : ℤ) : negBit c e = signBit e := by
  unfold negBit signBit
  rcases u with hu|hu <;> rw [hu] <;> norm_num <;> omega

theorem negative (u : ULong c) (e : ℤ) (lo : -8 ≤ e) (hi : e ≤ 7) :
    decide (negBit c e = 1) = decide (e < 0) := by
  rw [sign_cast u,sign_spec e lo hi]
  split <;> simp_all

def scalarDigits (B : ℕ) : ℕ → ℕ → Digits
  | 0, _ => []
  | i+1, a => (a%B)::scalarDigits B i (a/B)

theorem scalar_zero (B n : ℕ) : scalarDigits B n 0 = List.replicate n 0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp [scalarDigits,ih,List.replicate_succ]

def scalar (c : FieldCtx h) (a : ℕ) := scalarDigits c.B c.cap a

theorem scalar_exact {a : ℕ} (small : a < c.B) :
    Chord.C90.ZWords.Words c (scalar c a) a := by
  have len : 0 < c.cap := lt_of_lt_of_le c.spec.layout.2.2.1 c.spec.layout.2.2.2.1
  have rep : scalar c a = padded c.cap [a] := by
    unfold scalar padded
    cases e : c.cap with
    | zero => omega
    | succ k =>
      simp [scalarDigits,Nat.mod_eq_of_lt small,Nat.div_eq_of_lt small,scalar_zero]
  have ok : good c.B [a] := by simp [good,small]
  have pad := pad_exact c.spec.layout.2.1 ok (show [a].length ≤ c.cap by simp; omega)
  rw [rep]
  exact ⟨pad.1,pad.2.1,by rw [pad.2.2]; simp [Chord.C90.Montgomery.number]⟩

#print axioms word_select
#print axioms select_scan
#print axioms pick_eq
#print axioms pick_exact
#print axioms sign_cast
#print axioms negative
#print axioms scalar_zero
#print axioms scalar_exact
end Chord.ActionLinks
