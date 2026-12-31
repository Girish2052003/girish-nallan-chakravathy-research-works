import PrivateLadder

/-! Exact ordinary products, cofactor division and the positive scalar at
    every private slot. These arguments apply to any selected sublist. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
variable {h n : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {xs : Digits} {a q : ℕ}

def divideBy (c : FieldCtx h) (xs : Digits) (q : ℕ) :=
  (divide c.U c.B q xs).1

theorem divide_exact (wx : Words c xs (q*a)) (small : q<c.B) (pos : 0<q) :
    Words c (divideBy c xs q) a ∧ (divide c.U c.B q xs).2 = 0 := by
  have work := div_exact c.width.full small pos wx.limbs
  have val := div_value c.width.full small pos wx.limbs
  refine ⟨⟨work.1.trans wx.size,work.2.1,?_⟩,?_⟩
  · rw [divideBy,val.1,wx.val,Nat.mul_div_cancel_left _ pos]
  · rw [val.2,wx.val,Nat.mul_mod_right]

theorem quotient_words (wx : Words c xs (qs.prod*a)) (d : Degrees c qs) :
    Words c (qs.foldl (divideBy c) xs) a := by
  induction qs generalizing xs with
  | nil => simpa using wx
  | cons q qs ih =>
    have tail := d.sub (List.sublist_cons_of_sublist q (List.Sublist.refl qs))
    rw [List.prod_cons,Nat.mul_assoc] at wx
    have e := d q List.mem_cons_self
    exact ih (divide_exact wx e.2 e.1).1 tail

def numbers (c : FieldCtx h) (qs sub : List ℕ) :=
  sub.foldl (fun w q => (scaleBy c w.1 q, divideBy c w.2 q)) (scalar c 1, order c qs)

theorem split_numbers (c : FieldCtx h) (qs sub : List ℕ) :
    numbers c qs sub = (product c sub,sub.foldl (divideBy c) (order c qs)) := by
  have one : scalar c 1 = scalarOne c := by
    have a := scalar_exact (c:=c) (lt_trans (by decide : 1 < 4) c.width.word)
    have b := scalar_one c
    exact unique_digits a.limbs b.limbs (a.size.trans b.size.symm) (a.val.trans b.val.symm)
  simp only [numbers,Abscissa.Array.product,one]
  generalize scalarOne c = lhs
  generalize order c qs = rhs
  induction sub generalizing lhs rhs with
  | nil => rfl
  | cons q sub ih => exact ih _ _

def cofactor (h : ℕ) (sub : List ℕ) := (2*h+1+1)/sub.prod

structure Ready (c : FieldCtx h) (sub : List ℕ) : Prop where
  good : ∀ q ∈ sub, ValidDegree c q
  exactOrder : 2*h+1+1 = sub.prod*cofactor h sub

variable {sub : List ℕ}

theorem sub_ready (fac : Factors c qs) (incl : sub.Sublist qs) : Ready c sub := by
  constructor
  · intro q hq
    have mem := incl.subset hq
    exact ⟨(fac.digits q mem).2,(fac.primes.2 q mem).2⟩
  · have divides : sub.prod ∣ 2*h+1+1 := by
      rw [← fac.shape]
      exact dvd_mul_of_dvd_right incl.prod_dvd_prod _
    exact (Nat.mul_div_cancel' divides).symm

theorem numbers_exact (fac : Factors c qs) (r : Ready c sub) :
    let nums := numbers c qs sub
    Words c nums.1 sub.prod ∧ Words c nums.2 (cofactor h sub) ∧
    0 < cofactor h sub := by
  have d : Degrees c sub := by
    intro q m
    have hh := r.good q m
    exact ⟨by have := hh.odd; omega,hh.small⟩
  have pos : 0 < cofactor h sub := by
    by_contra no
    have eq := r.exactOrder
    rw [show cofactor h sub = 0 by omega,Nat.mul_zero] at eq
    omega
  have le : sub.prod ≤ 2*h+1+1 := by
    calc
      _ ≤ sub.prod*cofactor h sub := Nat.le_mul_of_pos_right _ pos
      _ = _ := r.exactOrder.symm
  have fit : sub.prod < c.B^c.cap := by have := scalar_room c; omega
  have ord := order_exact fac
  rw [r.exactOrder] at ord
  rw [split_numbers]
  exact ⟨product_exact d fit,quotient_words ord d,pos⟩

#print axioms divide_exact
#print axioms quotient_words
#print axioms split_numbers
#print axioms sub_ready
#print axioms numbers_exact
end Chord.ActionLinks
