import ActionSource

/-! A small control independent of the algebraic proof. Keep field operators
    opaque so the negative replay distinguishes subtraction from addition
    directly in the extracted term. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords

theorem image_denominator {h : ℕ} (c : FieldCtx h) (N U M : Point) :
    (Source.extend c N U M).2 =
      mul c N.2 (sub c (mul c U.1 M.1) (mul c U.2 M.2)) := by
  unfold Source.extend
  with_reducible rfl

#print axioms image_denominator
end Chord.ActionLinks
