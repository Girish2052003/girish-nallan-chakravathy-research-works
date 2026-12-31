import Scalar
import Machine
import Encoding

/-! Composition from the digit scans to the actual active output lists.
    Selection uses the returned borrow or the low bit, just as in field.c.
    Unused capacity is represented by explicit zero padding. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

structure Width (U B : Nat) : Prop where
  word : 4<B
  even : B%2=0
  full : B*B≤U
  twice : 2*B≤U
  cut : B*2 ∣ U

theorem widths :
    Width (2^64) (2^32) ∧ Width (2^32) (2^16) ∧ Width (2^64) (2^16) := by
  constructor
  · constructor <;> decide +kernel
  constructor <;> constructor <;> decide +kernel

def reduced (U B : Nat) (ps xs : List Nat) :=
  let d := scan (subColumn U B) xs ps 0
  if d.2=0 then d.1 else xs

def digitAdd (U B : Nat) (ps xs ys : List Nat) :=
  reduced U B ps (scan (addColumn U B) xs ys 0).1

def digitSub (U B : Nat) (ps xs ys : List Nat) :=
  let d := scan (subColumn U B) xs ys 0
  let t := scan (addColumn U B) d.1 ps 0
  if d.2=1 then t.1 else d.1

def digitHalf (U B : Nat) (ps xs : List Nat) :=
  let t := scan (addColumn U B) xs ps 0
  (halves B (if xs.headD 0 % 2 = 1 then t.1 else xs)).1

def digitMul (U B f : Nat) (ps xs ys : List Nat) :=
  reduced U B ps (execute U B f ps ys xs (List.replicate ps.length 0))

def padded (cap : Nat) (xs : List Nat) :=
  xs ++ List.replicate (cap-xs.length) 0

variable {U B f n cap : Nat} {ps xs ys : List Nat}

theorem pad_exact (hb : 0<B) (ok : good B xs) (fit : xs.length≤cap) :
    (padded cap xs).length=cap ∧ good B (padded cap xs) ∧
    number B (padded cap xs) = number B xs := by
  unfold padded
  refine ⟨by simp; omega, ?_, ?_⟩
  · intro d mem
    rcases List.mem_append.mp mem with e|e
    · exact ok d e
    · rw [(List.mem_replicate.mp e).2]
      exact hb
  · generalize cap-xs.length = n
    induction xs with
    | nil => simp [number,initialized]
    | cons d ds ih =>
      rw [List.cons_append,number,number,ih]
      · intro x mem
        exact ok x (by simp [mem])
      · simp at fit
        omega

theorem reduced_eq (w : Width U B) (hp : good B ps) (hx : good B xs)
    (len : xs.length=ps.length) :
    let r := reduced U B ps xs
    r.length = ps.length ∧ good B r ∧
    number B r = conditionalSub (B^ps.length) (number B ps) (number B xs) := by
  have work := scan_minus w.twice w.cut hx hp len (show 0<2 by decide)
  have val := scan_minus_packed w.twice w.cut hx hp len
  unfold reduced conditionalSub
  dsimp only
  rw [val.2]
  by_cases lt : number B xs < number B ps
  · simp [lt,hx,len]
  · simp only [lt,if_false,if_true]
    exact ⟨work.1.trans len, work.2.1, by rw [val.1,len]⟩

theorem add_eq (w : Width U B) (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (xl : xs.length=ps.length) (yl : ys.length=ps.length) :
    let r := digitAdd U B ps xs ys
    r.length=ps.length ∧ good B r ∧
    number B r = plusField (B^ps.length) (number B ps) (number B xs) (number B ys) := by
  have len := xl.trans yl.symm
  have work := scan_plus w.twice hx hy len (show 0<2 by decide)
  have val := scan_plus_packed w.twice hx hy len
  have red := reduced_eq w hp work.2.1 (work.1.trans xl)
  unfold digitAdd plusField
  exact ⟨red.1,red.2.1,by rw [red.2.2,val.1,xl]⟩

theorem sub_eq (w : Width U B) (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (xl : xs.length=ps.length) (yl : ys.length=ps.length) :
    let r := digitSub U B ps xs ys
    r.length=ps.length ∧ good B r ∧
    number B r = minusField (B^ps.length) (number B ps) (number B xs) (number B ys) := by
  have len := xl.trans yl.symm
  have work := scan_minus w.twice w.cut hx hy len (show 0<2 by decide)
  have val := scan_minus_packed w.twice w.cut hx hy len
  have al := work.1.trans xl
  have a := scan_plus w.twice work.2.1 hp al (show 0<2 by decide)
  have av := scan_plus_packed w.twice work.2.1 hp al
  unfold digitSub minusField
  dsimp only
  rw [val.2]
  by_cases lt : number B xs < number B ys
  · simp only [lt,if_true]
    exact ⟨a.1.trans al,a.2.1,by rw [av.1,al,val.1,xl]⟩
  · simp only [lt,if_false,Nat.zero_ne_one]
    exact ⟨al,work.2.1,by rw [val.1,xl]⟩

theorem half_eq (w : Width U B) (hp : good B ps) (hx : good B xs)
    (len : xs.length=ps.length) (room : 2*number B ps ≤ B^ps.length)
    (small : number B xs < number B ps) :
    let r := digitHalf U B ps xs
    r.length=ps.length ∧ good B r ∧ number B r = halfField (number B ps) (number B xs) := by
  have work := scan_plus w.twice hx hp len (show 0<2 by decide)
  have val := scan_plus_packed w.twice hx hp len
  have hb : 2<B := Nat.lt_trans (by decide : 2<4) w.word
  have dv : 2∣B := Nat.dvd_of_mod_eq_zero w.even
  unfold digitHalf halfField
  dsimp only
  rw [low_digit hx, Nat.mod_mod_of_dvd _ dv]
  by_cases h : number B xs%2=1
  · rw [if_pos h,if_pos h]
    have div := halves_exact w.full hb w.even work.2.1
    refine ⟨div.1.trans (work.1.trans len),div.2.1,?_⟩
    rw [div.2.2.1,val.1,packedPlus,len,Nat.mod_eq_of_lt (by omega)]
  · rw [if_neg h,if_neg h]
    have div := halves_exact w.full hb w.even hx
    exact ⟨div.1.trans len,div.2.1,div.2.2.1⟩

theorem mul_eq (w : Width U B) (hf : f<B)
    (hp : good B ps) (hx : good B xs) (hy : good B ys)
    (pl : ps.length=n+1) (xl : xs.length=n+1) (yl : ys.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1))
    (factor : (1+f*number B ps)%B=0) (yval : number B ys < number B ps) :
    let out := digitMul U B f ps xs ys
    out.length=ps.length ∧ good B out ∧
    law (B^(n+1)) (number B ps) (number B xs) (number B ys) (number B out) := by
  have zero : good B (List.replicate ps.length 0) := by
    intro x h
    obtain ⟨_,hx⟩ := List.mem_replicate.mp h
    omega
  have tl : (List.replicate ps.length (0 : Nat)).length = n+1 := by simp [pl]
  have zval : number B (List.replicate ps.length 0) < 2*number B ps := by
    rw [initialized]; omega
  have a := rounds_exact w.full hf hp hx hy zero pl yl tl room factor yval zval
  have red := reduced_eq w hp a.2.1 (a.1.trans pl.symm)
  unfold digitMul
  dsimp only
  rw [execute_eq pl yl tl]
  refine ⟨red.1,red.2.1,?_⟩
  rw [red.2.2]
  exact product_exact w.full hf hp hx hy pl xl yl room factor yval

#print axioms widths
#print axioms pad_exact
#print axioms reduced_eq
#print axioms add_eq
#print axioms sub_eq
#print axioms half_eq
#print axioms mul_eq
end Chord.C90.Limbs
