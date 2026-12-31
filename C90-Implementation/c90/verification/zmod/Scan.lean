import Concrete

/-! Interpretation of the two helper contracts used for loop progress in
    the public validator. Decoding multiplies by ordinary one. The distance
    is zero at the stopping coordinate. It falls by one even at wraparound. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

variable {h : ℕ} {c : FieldCtx h} {xs ys : List ℕ} {x : R h}

def decoded (c : FieldCtx h) (xs : List ℕ) :=
  number c.B (mul c xs (constantsOf c).unit)

def distance (c : FieldCtx h) (xs : List ℕ) : ℕ :=
  if decoded c xs = 0 then 0 else (2*h+1) - decoded c xs

theorem scan_value (rx : Represents c xs x) : decoded c xs = x.val :=
  (leave_exact rx (constantsOf c).unitFits (constantsOf c).unitVal).2

theorem scan_range (rx : Represents c xs x) : decoded c xs < 2*h+1 := by
  rw [scan_value rx]
  exact ZMod.val_lt x

theorem scan_zero (rx : Represents c xs x) :
    number c.B xs = 0 ↔ decoded c xs = 0 := by
  constructor
  · intro hx
    rw [scan_value (encoded_zero rx.1 hx), ZMod.val_zero]
  · intro hx
    rw [scan_value rx] at hx
    rw [encoding_eq rx, hx, encode, Nat.mul_zero, Nat.zero_mod]

theorem scan_unit (ctx : FieldCtx h) : (1 : R h).val = 1 := by
  have pos := ctx.spec.prime.1
  calc
    _ = (((1 : ℕ) : R h)).val := by simp only [Nat.cast_one]
    _ = 1 := by rw [ZMod.val_natCast,Nat.mod_eq_of_lt (by omega : 1 < 2*h+1)]

theorem scan_successor (rx : Represents c xs x) (one : Represents c ys 1) :
    decoded c (add c xs ys) =
      if decoded c xs + 1 = 2*h+1 then 0 else decoded c xs + 1 := by
  have lt : x.val < 2*h+1 := ZMod.val_lt x
  rw [scan_value (encoded_add rx one),scan_value rx,ZMod.val_add]
  rw [scan_unit c]
  split
  · rename_i eq
    rw [eq,Nat.mod_self]
  · exact Nat.mod_eq_of_lt (by omega)

theorem scan_start (one : Represents c ys 1) :
    decoded c (add c ys ys) = 2 ∧ distance c (add c ys ys) = (2*h+1)-2 := by
  have pos := c.spec.prime.1
  have unit : decoded c ys = 1 := by
    rw [scan_value one,scan_unit c]
  have start := scan_successor one one
  rw [unit,if_neg (by omega : 1+1 ≠ 2*h+1)] at start
  exact ⟨start,by simp [distance,start]⟩

theorem scan_progress (rx : Represents c xs x) (one : Represents c ys 1)
    (live : number c.B xs ≠ 0) :
    Represents c (add c xs ys) (x+1) ∧
    distance c (add c xs ys) + 1 = distance c xs := by
  refine ⟨encoded_add rx one,?_⟩
  have nonzero : decoded c xs ≠ 0 := mt (scan_zero rx).mpr live
  have lt := scan_range rx
  unfold distance
  rw [scan_successor rx one,if_neg nonzero]
  split <;> simp_all
  omega

#print axioms scan_value
#print axioms scan_range
#print axioms scan_zero
#print axioms scan_unit
#print axioms scan_successor
#print axioms scan_start
#print axioms scan_progress
end Chord.C90.ZWords
