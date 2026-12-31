import FoldBridge

/-! Full-capacity integer operations used by translate in chord.c.
    The digit modulus is h+1, the context's ordinary half-order. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

variable {h : ℕ}

def applyDigit (c : FieldCtx h) (m xs pad : List ℕ) :=
  let u := iadd c xs pad
  let t := isub c u m
  if lt c u m=0 then t else u

def undoDigit (c : FieldCtx h) (m xs pad : List ℕ) :=
  let bit := lt c xs pad
  let t := iadd c xs m
  isub c (if bit=1 then t else xs) pad

variable {c : FieldCtx h} {m xs pad : List ℕ} {a b : Digit h}

theorem plus_value (a b : Digit h) : (a+b).val=(a.val+b.val)%(h+1) := by
  rw [← ZMod.val_natCast,Nat.cast_add,ZMod.natCast_zmod_val,ZMod.natCast_zmod_val]

theorem minus_value (a b : Digit h) : (a-b).val=(a.val+(h+1)-b.val)%(h+1) := by
  have le : b.val≤a.val+(h+1) := by have := ZMod.val_lt b; omega
  rw [← ZMod.val_natCast,Nat.cast_sub le,Nat.cast_add,ZMod.natCast_self,add_zero,
      ZMod.natCast_zmod_val,ZMod.natCast_zmod_val]

theorem apply_digit (hm : Words c m (h+1)) (msg : Plain c xs a) (key : Plain c pad b) :
    Plain c (applyDigit c m xs pad) (a+b) := by
  have ha := ZMod.val_lt a
  have hb := ZMod.val_lt b
  have range := capacity c
  have sum := words_add msg key (by omega)
  unfold Plain applyDigit
  dsimp only
  rw [words_lt sum hm,plus_value]
  by_cases lt : a.val+b.val<h+1
  · rw [if_pos lt,if_neg (by decide : (1:ℕ)≠0),Nat.mod_eq_of_lt lt]
    exact sum
  · have le : h+1≤a.val+b.val := by omega
    rw [if_neg lt,if_pos rfl,Nat.mod_eq_sub_mod le,Nat.mod_eq_of_lt (by omega)]
    exact words_sub sum hm le

theorem undo_digit (hm : Words c m (h+1)) (msg : Plain c xs a) (key : Plain c pad b) :
    Plain c (undoDigit c m xs pad) (a-b) := by
  have ha := ZMod.val_lt a
  have hb := ZMod.val_lt b
  have range := capacity c
  have sum := words_add msg hm (by omega)
  unfold Plain undoDigit
  dsimp only
  rw [words_lt msg key,minus_value]
  by_cases lt : a.val<b.val
  · rw [if_pos lt,if_pos rfl,Nat.mod_eq_of_lt (by omega)]
    exact words_sub sum key (by omega)
  · rw [if_neg lt,if_neg (by decide : (0:ℕ)≠1),
        show a.val+(h+1)-b.val = a.val-b.val+(h+1) by omega,
        Nat.add_mod_right,Nat.mod_eq_of_lt (by omega)]
    exact words_sub msg key (by omega)

abbrev Buffers := List ℕ × List ℕ

def Message (c : FieldCtx h) (buf : Buffers) (msg : Msg h) :=
  Plain c buf.1 msg.1 ∧ Plain c buf.2 msg.2

def translatePair (c : FieldCtx h) (m : List ℕ) (buf pad : Buffers) :=
  (applyDigit c m buf.1 pad.1, applyDigit c m buf.2 pad.2)

def restorePair (c : FieldCtx h) (m : List ℕ) (buf pad : Buffers) :=
  (undoDigit c m buf.1 pad.1, undoDigit c m buf.2 pad.2)

variable {buf key : Buffers} {msg k : Msg h}

theorem message_unique {other : Buffers} (a : Message c buf msg) (b : Message c other msg) :
    buf=other := by
  apply Prod.ext
  · exact unique_digits a.1.limbs b.1.limbs (a.1.size.trans b.1.size.symm)
      (a.1.val.trans b.1.val.symm)
  · exact unique_digits a.2.limbs b.2.limbs (a.2.size.trans b.2.size.symm)
      (a.2.val.trans b.2.val.symm)

theorem translation (hm : Words c m (h+1)) (body : Message c buf msg)
    (pad : Message c key k) :
    Message c (translatePair c m buf key) (msg+k) :=
  ⟨apply_digit hm body.1 pad.1,apply_digit hm body.2 pad.2⟩

theorem restoration (hm : Words c m (h+1)) (body : Message c buf msg)
    (pad : Message c key k) :
    Message c (restorePair c m buf key) (msg-k) :=
  ⟨undo_digit hm body.1 pad.1,undo_digit hm body.2 pad.2⟩

theorem translation_inverse (hm : Words c m (h+1)) (body : Message c buf msg)
    (pad : Message c key k) :
    restorePair c m (translatePair c m buf key) key = buf := by
  have restored := restoration hm (translation hm body pad) pad
  rw [add_sub_cancel_right] at restored
  exact message_unique restored body

#print axioms plus_value
#print axioms minus_value
#print axioms apply_digit
#print axioms undo_digit
#print axioms message_unique
#print axioms translation
#print axioms restoration
#print axioms translation_inverse
end Chord.C90.ZWords
