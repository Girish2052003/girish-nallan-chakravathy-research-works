import FoldBridge

/-! Initial range test, wrapped unsigned zero predicate and context
    constants in the little-endian Montgomery digit model. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords

abbrev Digits := List ℕ
abbrev Point := Digits × Digits
variable {h : ℕ} {c : FieldCtx h} {xs ys : Digits} {a b : ℕ}

def compare (c : FieldCtx h) (xs ys : Digits) : ℤ :=
  (lt c ys xs : ℤ) - (lt c xs ys : ℤ)

theorem compare_lt (hx : Words c xs a) (hy : Words c ys b) :
    compare c xs ys < 0 ↔ a < b := by
  rw [compare,words_lt hy hx,words_lt hx hy]
  split <;> split <;> omega

theorem compare_modulus (hx : Words c xs a) :
    compare c xs (padded c.cap c.ps) < 0 ↔ a < 2*h+1 :=
  compare_lt hx (words_pad c.hp c.len c.pm)

theorem or_zero (x y : ℕ) : x ||| y = 0 ↔ x = 0 ∧ y = 0 := by
  constructor
  · intro eq
    have both : ∀ i, x.testBit i = false ∧ y.testBit i = false := by
      intro i
      apply Bool.or_eq_false_iff.mp
      rw [← Nat.testBit_or,eq]
      simp
    exact ⟨Nat.eq_of_testBit_eq (fun i => by simpa using (both i).1),
           Nat.eq_of_testBit_eq (fun i => by simpa using (both i).2)⟩
  · rintro ⟨rfl,rfl⟩
    rfl

theorem or_fold {k v : ℕ} (ok : good (2^k) xs) (bound : v < 2^k) :
    let out := xs.foldl (· ||| ·) v
    out < 2^k ∧ (out=0 ↔ v=0 ∧ number (2^k) xs=0) := by
  induction xs generalizing v with
  | nil => simp [bound,number]
  | cons d ds ih =>
    simp only [good,List.forall_mem_cons] at ok
    have step := ih ok.2 (Nat.or_lt_two_pow bound ok.1)
    simp only [List.foldl_cons,number]
    rw [step.2,or_zero]
    exact ⟨step.1,by simp [Nat.add_eq_zero_iff, Nat.mul_eq_zero, and_assoc]⟩

def zeroBit (c : FieldCtx h) (xs : Digits) :=
  let v := xs.foldl (· ||| ·) 0
  ((v+c.U-1)%c.U)/c.B%2

theorem radix (c : FieldCtx h) : ∃ k, 0 < k ∧ c.B = 2^k := by
  rcases c.spec.layout.1 with h|h
  · exact ⟨16,by decide,h.1⟩
  · exact ⟨32,by decide,h.1⟩

theorem zero_bit (c : FieldCtx h) (ok : good c.B xs) :
    zeroBit c xs = if number c.B xs=0 then 1 else 0 := by
  obtain ⟨k,width,e⟩ := radix c
  have limits : 1 < c.B := e.symm ▸ Nat.one_lt_two_pow width.ne'
  let v := xs.foldl (· ||| ·) 0
  have step : v < c.B ∧ (v = 0 ↔ 0=0 ∧ number c.B xs=0) := by
    rw [e] at ok ⊢
    exact or_fold ok (Nat.pow_pos (by decide))
  have sub := sub_column c.width.twice c.width.cut step.1 limits (by decide : 0<2)
  have he : (subColumn c.U c.B v 1 0).2 = zeroBit c xs := by
    simp [subColumn,zeroBit,v]
  rw [← he]
  generalize subColumn c.U c.B v 1 0 = t at *
  obtain ⟨lo,hi,eq⟩ := sub
  rcases Nat.eq_zero_or_pos (number c.B xs) with z|nz
  · rw [if_pos z]
    have := step.2.mpr ⟨rfl,z⟩
    by_contra miss
    rw [show t.2 = 0 by omega, Nat.mul_zero] at eq
    omega
  · rw [if_neg nz.ne']
    have zn : v ≠ 0 := fun h => nz.ne' (step.2.mp h).2
    by_contra miss
    rw [show t.2 = 1 by omega, Nat.mul_one] at eq
    omega

def zero (c : FieldCtx h) (xs : Digits) :=
  decide (zeroBit c (padded c.cap xs) = 1)

theorem zero_exact {x : R h} (hx : Represents c xs x) :
    zero c xs = decide (x=0) := by
  have w := words_pad (c:=c) hx.1.limbs hx.1.size (encoding_eq hx)
  simp only [zero,zero_bit c w.limbs,w.val,zero_status c.spec.layout.2.2.2.2.2.2.2.1,
      Nat.mod_eq_of_lt (ZMod.val_lt x),ZMod.val_eq_zero]
  by_cases z : x=0 <;> simp [z]

def cleared (c : FieldCtx h) : Digits := List.replicate c.n 0

theorem cleared_exact (c : FieldCtx h) : Represents c (cleared c) 0 := by
  have eq : number c.B (cleared c) = 0 := initialized _ _
  apply encoded_zero _ eq
  refine ⟨by simp [cleared],?_,by rw [eq]; omega⟩
  intro d mem
  rw [(List.mem_replicate.mp mem).2]
  exact c.spec.layout.2.1

structure Constants (c : FieldCtx h) where
  unit : Digits
  active : Fits c unit
  val : number c.B unit = c.one

variable (k : Constants c)

def two (k : Constants c) := add c k.unit k.unit

theorem unit_exact : Represents c k.unit 1 := by
  obtain ⟨_,_,_,_,_,_,_,_,one,_⟩ := c.spec.layout
  exact ⟨k.active,by rw [k.val,one,ZMod.natCast_mod,mul_one]⟩

theorem two_exact : Represents c (two k) 2 := by
  rw [show (2 : R h) = 1 + 1 by ring]
  exact encoded_add (unit_exact k) (unit_exact k)

#print axioms compare_lt
#print axioms compare_modulus
#print axioms or_zero
#print axioms or_fold
#print axioms radix
#print axioms zero_bit
#print axioms zero_exact
#print axioms cleared_exact
#print axioms unit_exact
#print axioms two_exact
end Chord.Abscissa.Array
