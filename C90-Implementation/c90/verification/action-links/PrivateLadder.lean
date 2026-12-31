import Quotient

/-! The private caller ignores the status, unlike public validation. This
    models the write to *out even if the returned status is zero. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords
open Chord.Abscissa (parity)
open Chord.Projective (Frame Visit)
open Chord.ActionLinks.Source (Triple)

variable {h : ℕ} [Fact (2*h+1).Prime] {c : FieldCtx h}
variable {F D : Point} {f d : Pair h} {xs : Digits} {a : ℕ}

def privateMultiple (k : Constants c) (F D : Point) (xs : Digits) :=
  let b := width c
  if Abscissa.Words.bits b xs = 0 then (D,false) else
    let tail := Abscissa.Words.descending (Abscissa.Words.get b xs)
      (Abscissa.Words.bits b xs - 1)
    multiple k F D tail (Abscissa.Words.get b xs 0)

omit [Fact (2*h+1).Prime] in
theorem scalar_empty (k : Constants c) (F D : Point) (w : Words c xs 0) :
    privateMultiple k F D xs = (D,false) := by
  rw [privateMultiple]
  exact if_pos ((bits_from_scalar w).1.mpr rfl)

theorem ladder_exact (k : Constants c) (ef : Encodes c F f) (ed : Encodes c D d)
    (w : Words c xs a) (pos : 0 < a) :
    let out := privateMultiple k F D xs
    let x := Projective.multiple f.1 f.2 d (Abscissa.Words.tail a) (parity a)
    Encodes c out.1 x.1 ∧ out.2 = x.2 := by
  have bits := bits_from_scalar w
  simp only [privateMultiple, if_neg (mt bits.1.mp pos.ne'),bits.2.1,bits.2.2]
  exact multiple_exact k ef ed _ _

omit [Fact (2*h+1).Prime] in
theorem choose_exact (u : ULong c) (ef : Encodes c F f) (ed : Encodes c D d) (b : Bool) :
    Encodes c (Source.choose c F D b) (if b then d else f) := by
  have l := pick_exact u ef.1 ed.1 b
  have r := pick_exact u ef.2 ed.2 b
  cases b <;> exact ⟨l,r⟩

def visit (a ell : ℕ) (e : ℤ) : Visit :=
  ⟨Abscissa.Words.tail a,parity a,Abscissa.Words.tail ell,ell,e⟩

structure Stage where
  kernel : Point
  left : Point
  right : Point
  candidate : Triple

def stage (k : Constants c) (A : Triple) (xs : Digits) (ell : ℕ) (e : ℤ) : Stage :=
  let seed := Source.choose c A.left A.right (decide (negBit c e = 1))
  let B := (privateMultiple k A.f seed xs).1
  let degree := scalar c ell
  let L := (privateMultiple k A.f A.left degree).1
  let R := (privateMultiple k A.f A.right degree).1
  ⟨B,L,R,Source.quotient k A.f B L R ell⟩

def Staged (c : FieldCtx h) (A : Stage) (s : Frame (R h)) (v : Visit) :=
  let b := (Projective.kernel s v).1
  let l := (Projective.strip s v s.left).1
  let r := (Projective.strip s v s.right).1
  Encodes c A.kernel b ∧ Encodes c A.left l ∧ Encodes c A.right r ∧
  Models c A.candidate (transformed s.f b l r v.ell)

structure ValidDegree (c : FieldCtx h) (ell : ℕ) : Prop where
  small : ell < c.B
  odd : ell%2 = 1

variable {ell : ℕ} {A : Triple} {s : Frame (R h)} {e : ℤ}

theorem strip_exact (k : Constants c) (ef : Encodes c F f) (ed : Encodes c D d)
    (degree : ValidDegree c ell) :
    Encodes c (privateMultiple k F D (scalar c ell)).1
      (Projective.multiple f.1 f.2 d (Abscissa.Words.tail ell) true).1 := by
  have odd := degree.odd
  have pos : 0 < ell := by omega
  have val := (ladder_exact k ef ed (scalar_exact degree.small) pos).1
  simpa only [parity,odd,decide_true] using val

theorem stage_exact (k : Constants c) (u : ULong c) (m : Models c A s)
    (degree : ValidDegree c ell) (wk : Words c xs a) (pos : 0 < a)
    (lo : -8 ≤ e) (hi : e ≤ 7) :
    Staged c (stage k A xs ell e) s (visit a ell e) := by
  have seed := choose_exact u m.2.1 m.2.2 (decide (negBit c e = 1))
  rw [negative u e lo hi] at seed
  simp only [decide_eq_true_eq] at seed
  have b := (ladder_exact k m.1 seed wk pos).1
  have l := strip_exact k m.1 m.2.1 degree
  have r := strip_exact k m.1 m.2.2 degree
  rw [stage]
  rw [negative u e lo hi]
  exact ⟨b,l,r,quotient_exact k m.1 b l r ell⟩

#print axioms scalar_empty
#print axioms ladder_exact
#print axioms choose_exact
#print axioms strip_exact
#print axioms stage_exact
end Chord.ActionLinks
