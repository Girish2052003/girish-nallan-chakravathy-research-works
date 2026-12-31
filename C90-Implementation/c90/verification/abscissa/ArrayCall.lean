import ArrayLadder
import ArrayScalars

/-! The scalar words supply both the loop length and all bit reads.
    Failure is distinguished from every projective output. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.ZWords

variable {h : ℕ} {c : FieldCtx h} {F D : Point} {f d p : Pair h}
variable {xs : Digits} {a : ℕ}

def width (c : FieldCtx h) := if c.B=2^16 then 16 else 32

theorem width_exact (c : FieldCtx h) : 0 < width c ∧ c.B=2^(width c) := by
  unfold width
  split
  · exact ⟨by decide,by assumption⟩
  · rcases c.spec.layout.1 with h|h
    · exact False.elim (by have := h.1; contradiction)
    · exact ⟨by decide,h.1⟩

theorem bits_from_scalar (wx : Chord.C90.ZWords.Words c xs a) :
    let b := width c
    (Words.bits b xs = 0 ↔ a=0) ∧
    Words.descending (Words.get b xs) (Words.bits b xs - 1) = Words.tail a ∧
    Words.get b xs 0 = parity a := by
  have w := width_exact c
  have ok := wx.limbs
  have eq := wx.val
  rw [w.2] at ok eq
  rw [← eq]
  exact ⟨Words.count_zero ok,Words.tail_from_array w.1 ok,Words.parity_from_array w.1 ok⟩

def call (k : Constants c) (F D : Point) (xs : Digits) : Option Point :=
  let b := width c
  if Words.bits b xs = 0 then none else
    let tail := Words.descending (Words.get b xs) (Words.bits b xs - 1)
    let out := multiple k F D tail (Words.get b xs 0)
    if out.2 then some out.1 else none

variable [Fact (2*h+1).Prime]

theorem call_exact (k : Constants c) (ef : Encodes c F f) (ed : Encodes c D d)
    (wx : Chord.C90.ZWords.Words c xs a) :
    Option.Rel (Encodes c) (call k F D xs) (checked f.1 f.2 d a) := by
  have bits := bits_from_scalar wx
  have res := multiple_exact k ef ed (Words.tail a) (parity a)
  unfold call checked
  dsimp only
  rw [bits.2.1,bits.2.2,res.2]
  by_cases z : a=0
  · rw [if_pos (bits.1.mpr z),if_pos z]
    exact .none
  · rw [if_neg (mt bits.1.mp z),if_neg z]
    split
    · exact .some res.1
    · exact .none

theorem call_output (k : Constants c) (ef : Encodes c F f) (ed : Encodes c D d)
    (wx : Chord.C90.ZWords.Words c xs a) (ok : checked f.1 f.2 d a = some p) :
    ∃ P, call k F D xs = some P ∧ Encodes c P p := by
  have correct := call_exact k ef ed wx
  rw [ok] at correct
  generalize call k F D xs = out at *
  cases correct with
  | some e => exact ⟨_,rfl,e⟩

#print axioms width_exact
#print axioms bits_from_scalar
#print axioms call_exact
#print axioms call_output
end Chord.Abscissa.Array
