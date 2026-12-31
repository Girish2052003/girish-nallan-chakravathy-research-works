import ArrayCurve

/-! Full-capacity ordinary integers for the divisor tree. Scale scans
    discard the final carry only after the fit bound is used. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords

variable {h : ℕ} {c : FieldCtx h} {xs : Digits} {a q : ℕ} {qs : List ℕ}

/-- The one here is an ordinary scalar, not a Montgomery digit. -/
def scalarOne (c : FieldCtx h) := padded c.cap [1]

def scaleBy (c : FieldCtx h) (xs : Digits) (q : ℕ) :=
  (scale c.U c.B q xs 0).1

def product (c : FieldCtx h) (qs : List ℕ) :=
  qs.foldl (scaleBy c) (scalarOne c)

def bound (c : FieldCtx h) (xs : Digits) :=
  boundTest c.U c.B xs (padded c.cap c.ps)

def Degrees (c : FieldCtx h) (qs : List ℕ) :=
  ∀ q ∈ qs, 0 < q ∧ q < c.B

theorem scalar_one (c : FieldCtx h) : Chord.C90.ZWords.Words c (scalarOne c) 1 := by
  have pos := c.spec.layout.2.2.1
  have fit := c.spec.layout.2.2.2.1
  have ok : good c.B [1] := by simp [good]; have := c.width.word; omega
  have z := pad_exact c.spec.layout.2.1 ok (show [1].length ≤ c.cap by simp; omega)
  exact ⟨z.1,z.2.1,by rw [scalarOne,z.2.2]; simp [number]⟩

theorem scalar_room (c : FieldCtx h) : 4*(2*h+1) < c.B^c.cap :=
  Nat.lt_of_lt_of_le c.spec.layout.2.2.2.2.2.1
    (Nat.pow_le_pow_right c.spec.layout.2.1 c.spec.layout.2.2.2.1)

theorem scale_exact (wx : Chord.C90.ZWords.Words c xs a)
    (small : q<c.B) (fit : a*q < c.B^c.cap) :
    Chord.C90.ZWords.Words c (scaleBy c xs q) (a*q) := by
  have step := scale_mod c.width.full small wx.limbs
  have val := step.2.2
  rw [wx.size,wx.val,Nat.mul_comm q,Nat.mod_eq_of_lt fit] at val
  exact ⟨step.1.trans wx.size,step.2.1,val⟩

namespace Degrees
theorem sub {rs : List ℕ} (d : Degrees c qs) (sub : rs.Sublist qs) :
    Degrees c rs := fun i m => d i (sub.subset m)

theorem pos (d : Degrees c qs) : 0 < qs.prod :=
  Nat.pos_of_ne_zero (List.prod_ne_zero (fun e => (d 0 e).1.false))

theorem less {rs : List ℕ} (d : Degrees c qs) (sub : rs.Sublist qs) :
    rs.prod ≤ qs.prod := Nat.le_of_dvd d.pos sub.prod_dvd_prod

end Degrees

theorem scale_loop (wx : Chord.C90.ZWords.Words c xs a) (d : Degrees c qs)
    (fit : a*qs.prod < c.B^c.cap) :
    Chord.C90.ZWords.Words c (qs.foldl (scaleBy c) xs) (a*qs.prod) := by
  induction qs generalizing xs a with
  | nil => simpa
  | cons q qs ih =>
    have tail := d.sub (List.sublist_cons_of_sublist q (List.Sublist.refl qs))
    rw [List.prod_cons,← Nat.mul_assoc] at fit ⊢
    have le : a*q ≤ a*q*qs.prod := Nat.le_mul_of_pos_right _ tail.pos
    exact ih (scale_exact wx (d q (by simp)).2 (lt_of_le_of_lt le fit)) tail fit

theorem product_exact (d : Degrees c qs) (fit : qs.prod < c.B^c.cap) :
    Chord.C90.ZWords.Words c (product c qs) qs.prod := by
  simpa only [product,Nat.one_mul] using
    scale_loop (scalar_one c) d (by simpa only [Nat.one_mul] using fit)

theorem bound_exact (wx : Chord.C90.ZWords.Words c xs a) :
    bound c xs = true ↔ 4*(2*h+1) < a^2 := by
  have mod := words_pad (c:=c) c.hp c.len c.pm
  have exactBound := Chord.C90.Limbs.bound_exact c.width.full c.width.word
    wx.limbs mod.limbs (wx.size.trans mod.size.symm)
    (by rw [mod.val,mod.size]; exact scalar_room c)
  rw [wx.val,mod.val] at exactBound
  rw [sq]
  exact exactBound

#print axioms scalar_one
#print axioms scalar_room
#print axioms scale_exact
namespace Degrees
#print axioms sub
#print axioms pos
#print axioms less
end Degrees
#print axioms scale_loop
#print axioms product_exact
#print axioms bound_exact
end Chord.Abscissa.Array
