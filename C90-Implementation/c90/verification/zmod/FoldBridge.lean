import MontBridge

/-! The fold in chord.c first multiplies by ordinary one. Then the
    full-capacity integer operations compute p-x and select the smaller
    value. When x=0, p-x is p and the selected value is zero. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

variable {h : ℕ}

structure Words (c : FieldCtx h) (xs : List ℕ) (v : ℕ) : Prop where
  size : xs.length=c.cap
  limbs : good c.B xs
  val : number c.B xs=v

abbrev Plain (c : FieldCtx h) (xs : List ℕ) (x : Digit h) := Words c xs x.val

def iadd (c : FieldCtx h) (xs ys : List ℕ) := (scan (addColumn c.U c.B) xs ys 0).1
def isub (c : FieldCtx h) (xs ys : List ℕ) := (scan (subColumn c.U c.B) xs ys 0).1
def lt (c : FieldCtx h) (xs ys : List ℕ) := (scan (subColumn c.U c.B) xs ys 0).2

def foldArray (c : FieldCtx h) (unit xs : List ℕ) :=
  let normalized := padded c.cap (mul c xs unit)
  let t := isub c (padded c.cap c.ps) normalized
  if lt c t normalized=1 then t else normalized

variable {c : FieldCtx h} {xs ys unit : List ℕ} {a b : ℕ} {x : R h}

theorem capacity (c : FieldCtx h) : 2*(h+1) ≤ c.B^c.cap := by
  have layout := c.spec.layout
  have fit := Nat.pow_le_pow_right layout.2.1 layout.2.2.2.1
  have room := layout.2.2.2.2.2.1
  omega

theorem words_pad (ok : good c.B xs) (len : xs.length=c.n) (val : number c.B xs=a) :
    Words c (padded c.cap xs) a := by
  have layout := c.spec.layout
  have fit : xs.length≤c.cap := by rw [len]; exact layout.2.2.2.1
  have pad := pad_exact layout.2.1 ok fit
  exact ⟨pad.1,pad.2.1,pad.2.2.trans val⟩

theorem words_add (wx : Words c xs a) (wy : Words c ys b) (fit : a+b<c.B^c.cap) :
    Words c (iadd c xs ys) (a+b) := by
  have len := wx.size.trans wy.size.symm
  have agg := scan_plus c.width.twice wx.limbs wy.limbs len (show 0<2 by decide)
  have val := (scan_plus_packed c.width.twice wx.limbs wy.limbs len).1
  rw [wx.size,wx.val,wy.val,packedPlus,Nat.mod_eq_of_lt fit] at val
  exact ⟨agg.1.trans wx.size,agg.2.1,val⟩

theorem words_sub (wx : Words c xs a) (wy : Words c ys b) (le : b≤a) :
    Words c (isub c xs ys) (a-b) := by
  have len := wx.size.trans wy.size.symm
  have agg := scan_minus c.width.twice c.width.cut wx.limbs wy.limbs len (show 0<2 by decide)
  have val := (scan_minus_packed c.width.twice c.width.cut wx.limbs wy.limbs len).1
  rw [no_borrow (digits_bound wx.limbs) (by rwa [wx.val,wy.val]),wx.val,wy.val] at val
  exact ⟨agg.1.trans wx.size,agg.2.1,val⟩

theorem words_lt (wx : Words c xs a) (wy : Words c ys b) :
    lt c xs ys = if a<b then 1 else 0 := by
  have val := (scan_minus_packed c.width.twice c.width.cut wx.limbs wy.limbs
    (wx.size.trans wy.size.symm)).2
  rw [wx.val,wy.val] at val
  exact val

theorem folded_min (x : R h) :
    (Chord.fold x).val = min x.val (2*h+1-x.val) := by
  rw [Chord.T1_range,ZMod.neg_val]
  split
  · subst x
    simp
  · rfl

theorem fold_exact (rx : Represents c xs x)
    (one : Fits c unit) (unitVal : number c.B unit=1) :
    Plain c (foldArray c unit xs) (Chord.fold x) := by
  have norm := leave_exact rx one unitVal
  have raw := words_pad (c:=c) norm.1.limbs norm.1.size norm.2
  have mod := words_pad (c:=c) c.hp c.len c.pm
  have diff := words_sub mod raw (Nat.le_of_lt (ZMod.val_lt x))
  unfold Plain foldArray
  dsimp only
  rw [folded_min,words_lt diff raw]
  by_cases less : 2*h+1-x.val<x.val
  · rw [if_pos less,if_pos rfl,min_eq_right (Nat.le_of_lt less)]
    exact diff
  · rw [if_neg less,if_neg (by decide : (0:ℕ)≠1),min_eq_left (Nat.le_of_not_gt less)]
    exact raw

#print axioms capacity
#print axioms words_pad
#print axioms words_add
#print axioms words_sub
#print axioms words_lt
#print axioms folded_min
#print axioms fold_exact
end Chord.C90.ZWords
