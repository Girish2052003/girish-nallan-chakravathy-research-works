import Agreement

/- An invariant for the two adjacent projective values in the Montgomery
   ladder in action.c. All field values have been decoded. -/
namespace Chord.Projective
open Chord.Extracted
variable {K : Type} [CommRing K]

abbrev Point (K : Type) := K × K
def alive (P : Point K) := P.1 ≠ 0 ∨ P.2 ≠ 0
def regular (a : K) := a+2 ≠ 0 ∧ a-2 ≠ 0
def ratio (a n d : K) := d ≠ 0 ∧ 4*n = (a+2)*d

def dbl (n d : K) (P : Point K) := twice P.1 P.2 n d
def addDiff (B P Q : Point K) := differential P.1 P.2 Q.1 Q.2 B.1 B.2

def relation (a : K) (B P Q : Point K) :=
  let (s,t) := B
  let (x,z) := P
  let (y,w) := Q
  (x*y-z*w)^2*t^2 + (x*w-z*y)^2*s^2 -
    2*s*t*((x*y+z*w)*(x*w+z*y)+2*a*x*z*y*w)

theorem symm_relation (a : K) (B P Q : Point K) :
    relation a B P Q = relation a B Q P := by unfold relation; dsimp; ring

theorem symm_diff (B P Q : Point K) : addDiff B P Q = addDiff B Q P := by
  simp only [addDiff,differential_value]
  apply Prod.ext <;> dsimp <;> ring

theorem initial {a n d : K} (h : ratio a n d) (B : Point K) :
    relation a B B (dbl n d B) = 0 := by
  rw [dbl,twice_value _ _ _ _ _ h.2]
  simp only [relation]
  ring

set_option maxHeartbeats 6000000 in
set_option maxRecDepth 8192 in
theorem advance_relation {a n d : K} (h : ratio a n d) (B P Q : Point K)
    (inv : relation a B P Q = 0) :
    relation a B (dbl n d P) (addDiff B P Q) = 0 := by
  obtain ⟨x,z⟩ := P
  obtain ⟨y,w⟩ := Q
  obtain ⟨s,t⟩ := B
  have step :
      relation a (s,t) (dbl n d (x,z)) (addDiff (s,t) (x,z) (y,w)) =
        16*d^2*(x^2-z^2)^2 * relation a (s,t) (x,z) (y,w) *
        ((x^2-z^2)^2 * relation a (s,t) (x,z) (y,w) +
         4*s*t*(w*x-y*z)*(x*y-w*z)*(2*a*x^3*z+2*a*x*z^3+x^4+6*x^2*z^2+z^4)) := by
    rw [dbl,twice_value _ _ _ _ _ h.2,addDiff,differential_value]
    simp only [relation]
    ring
  rw [step,inv,mul_zero,zero_mul]

#print axioms initial
#print axioms advance_relation
end Chord.Projective
