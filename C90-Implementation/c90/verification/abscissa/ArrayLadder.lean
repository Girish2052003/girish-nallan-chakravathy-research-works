import ArrayCurve

/-! Digit-level point arithmetic. Inputs and outputs contain active
    digits. Zero checks include their padding to capacity. -/
namespace Chord.Abscissa.Array
open Chord.C90.ZWords

variable {h : ℕ} {c : FieldCtx h}
variable {F D P Q : Point} {f d p q : Pair h}

def twice (c : FieldCtx h) (F P : Point) : Point :=
  let u := square c (add c P.1 P.2)
  let v := square c (sub c P.1 P.2)
  let delta := sub c u v
  let t := mul c v F.2
  (mul c u t, mul c delta (add c (mul c delta F.1) t))

def differential (c : FieldCtx h) (D P Q : Point) : Point :=
  let u := mul c (add c P.1 P.2) (sub c Q.1 Q.2)
  let v := mul c (sub c P.1 P.2) (add c Q.1 Q.2)
  (mul c D.2 (square c (add c u v)), mul c D.1 (square c (sub c u v)))

theorem twice_exact (ef : Encodes c F f) (ep : Encodes c P p) :
    Encodes c (twice c F P) (Chord.Projective.dbl f.1 f.2 p) := by
  dsimp only [Encodes,twice,Chord.Projective.dbl,Chord.Extracted.twice]
  have u := square_exact (encoded_add ep.1 ep.2)
  have v := square_exact (encoded_sub ep.1 ep.2)
  have delta := encoded_sub u v
  have t := encoded_mul v ef.2
  exact ⟨encoded_mul u t,encoded_mul delta (encoded_add (encoded_mul delta ef.1) t)⟩

theorem differential_exact (ed : Encodes c D d) (ep : Encodes c P p) (eq : Encodes c Q q) :
    Encodes c (differential c D P Q) (Chord.Projective.addDiff d p q) := by
  dsimp only [Encodes,differential,Chord.Projective.addDiff,Chord.Extracted.differential]
  have u := encoded_mul (encoded_add ep.1 ep.2) (encoded_sub eq.1 eq.2)
  have v := encoded_mul (encoded_sub ep.1 ep.2) (encoded_add eq.1 eq.2)
  exact ⟨encoded_mul ed.2 (square_exact (encoded_add u v)),
         encoded_mul ed.1 (square_exact (encoded_sub u v))⟩

variable [Fact (2*h+1).Prime]

def tick (c : FieldCtx h) (F D : Point) (LR : Point × Point) (bit : Bool) :=
  let S := differential c D LR.1 LR.2
  if bit then (S,twice c F LR.2) else (twice c F LR.1,S)

def Two (c : FieldCtx h) (LR : Point × Point) (lr : Pair h × Pair h) :=
  Encodes c LR.1 lr.1 ∧ Encodes c LR.2 lr.2

theorem tick_exact {LR : Point × Point} {lr : Pair h × Pair h}
    (ef : Encodes c F f) (ed : Encodes c D d) (e : Two c LR lr) (bit : Bool) :
    Two c (tick c F D LR bit) (Chord.Projective.tick f.1 f.2 d lr bit) := by
  have sum := differential_exact ed e.1 e.2
  cases bit
  · exact ⟨twice_exact ef e.1,sum⟩
  · exact ⟨sum,twice_exact ef e.2⟩

theorem iterate_exact {LR : Point × Point} {lr : Pair h × Pair h}
    (ef : Encodes c F f) (ed : Encodes c D d) (e : Two c LR lr) (tail : List Bool) :
    Two c (tail.foldl (tick c F D) LR)
      (tail.foldl (Chord.Projective.tick f.1 f.2 d) lr) := by
  induction tail generalizing LR lr with
  | nil => exact e
  | cons bit tail ih => exact ih (tick_exact ef ed e bit)

def restored (k : Constants c) (D raw : Point) (odd : Bool) :=
  let fallback := if odd then D else (k.unit,cleared c)
  let first := if zero c D.1 then fallback else raw
  if zero c D.2 then D else first

theorem restored_exact (k : Constants c) (ed : Encodes c D d) (ep : Encodes c P p)
    (odd : Bool) :
    Encodes c (restored k D P odd)
      (if d.2 = 0 then d else if d.1 = 0 then (if odd then d else (1,0)) else p) := by
  unfold restored
  simp only [zero_exact ed.1,zero_exact ed.2,decide_eq_true_eq]
  by_cases z : d.2 = 0
  · rw [if_pos z,if_pos z]
    exact ed
  rw [if_neg z,if_neg z]
  by_cases x : d.1 = 0
  · rw [if_pos x,if_pos x]
    cases odd
    · exact ⟨unit_exact k,cleared_exact c⟩
    · exact ed
  rw [if_neg x,if_neg x]
  exact ep

def multiple (k : Constants c) (F D : Point) (tail : List Bool) (odd : Bool) :=
  let raw := (tail.foldl (tick c F D) (D,twice c F D)).1
  let out := restored k D raw odd
  (out, !(zero c out.2 && zero c out.1))

theorem multiple_exact (k : Constants c) (ef : Encodes c F f) (ed : Encodes c D d)
    (tail : List Bool) (odd : Bool) :
    let a := multiple k F D tail odd
    let b := Chord.Projective.multiple f.1 f.2 d tail odd
    Encodes c a.1 b.1 ∧ a.2 = b.2 := by
  have init : Two c (D,twice c F D) (d,Chord.Projective.dbl f.1 f.2 d) :=
    ⟨ed,twice_exact ef ed⟩
  have run := iterate_exact ef ed init tail
  have output := restored_exact k ed run.1 odd
  refine ⟨output,?_⟩
  exact congrArg₂ (fun z x : Bool => !(z && x)) (zero_exact output.2) (zero_exact output.1)

#print axioms twice_exact
#print axioms differential_exact
#print axioms tick_exact
#print axioms iterate_exact
#print axioms restored_exact
#print axioms multiple_exact
end Chord.Abscissa.Array
