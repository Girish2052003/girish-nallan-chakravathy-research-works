/- Generated from action.c by source.py for both unsigned-long widths.
    Straight-line calls are translated. The control template is reviewed. -/
import ArrayControl

namespace Chord.Abscissa.Array.Source
open Chord.C90.Limbs Chord.C90.ZWords
variable {h : ℕ} {c : FieldCtx h}

def beginCurve (k : Constants c) (a : Digits) :=
  let t0 := add c a (two k)
  let t1 := halve c t0
  let t2 := halve c t1
  (t2, k.unit)

def double (c : FieldCtx h) (F P : Point) :=
  let t0 := add c P.1 P.2
  let t1 := sub c P.1 P.2
  let t2 := square c t0
  let t3 := square c t1
  let t4 := sub c t2 t3
  let t5 := mul c t3 F.2
  let t6 := mul c t2 t5
  let t7 := mul c t4 F.1
  let t8 := add c t7 t5
  let t9 := mul c t4 t8
  (t6, t9)

def sum (c : FieldCtx h) (D P Q : Point) :=
  let t0 := add c P.1 P.2
  let t1 := sub c Q.1 Q.2
  let t2 := mul c t0 t1
  let t3 := sub c P.1 P.2
  let t4 := add c Q.1 Q.2
  let t5 := mul c t3 t4
  let t6 := add c t2 t5
  let t7 := sub c t2 t5
  let t8 := square c t6
  let t9 := square c t7
  let t10 := mul c D.2 t8
  let t11 := mul c D.1 t9
  (t10, t11)

def testInput (k : Constants c) (a : Digits) :=
  let t0 := square c a
  let t1 := sub c t0 (two k)
  let t2 := sub c t1 (two k)
  t2

def run (k : Constants c) (qs : List ℕ) (xs : Digits) :=
  if qs.length=0 ∨ 131<qs.length ∨ compare c xs (padded c.cap c.ps) ≥ 0 then false
  else
    let a := xs.take c.n
    if legendre k qs (testInput k a) ≠ -1 then false
    else scan k (beginCurve k a) qs (2*h+1) (two k) (fun _ => false) (scalarOne c)

theorem begin_eq (k : Constants c) (a : Digits) : beginCurve k a = start k a := rfl
theorem double_eq (c : FieldCtx h) (F P : Point) : double c F P = twice c F P := rfl
theorem sum_eq (c : FieldCtx h) (D P Q : Point) :
    sum c D P Q = differential c D P Q := rfl
theorem test_eq (k : Constants c) (a : Digits) : testInput k a = discriminant k a := rfl

theorem run_eq [Fact (2*h+1).Prime] {qs : List ℕ} {xs : Digits} {a : ℕ}
    (k : Constants c) (fac : Factors c qs) (wx : Chord.C90.ZWords.Words c xs a) :
    run k qs xs = valid k qs xs := by
  rw [run,valid]
  split
  · rfl
  next ok =>
    have small := (compare_modulus wx).mp
      (lt_of_not_ge (fun bad => ok (Or.inr (Or.inr bad))))
    have same := gate_rebuilt k fac (canonical_input wx small).2
    simp only [test_eq,begin_eq,ne_eq,same]

#print axioms begin_eq
#print axioms double_eq
#print axioms sum_eq
#print axioms test_eq
#print axioms run_eq
end Chord.Abscissa.Array.Source
