import Alive
import LadderCode

namespace Chord.Projective
variable {K : Type} [Field K] {a n d : K}
def invariant (a : K) (B : Point K) (P : Point K × Point K) :=
  alive P.1 ∧ alive P.2 ∧ relation a B P.1 P.2 = 0

theorem tick_ok (two : (2 : K) ≠ 0) (curve : regular a) (h : ratio a n d)
    {B : Point K} (hs : B.1 ≠ 0) (ht : B.2 ≠ 0) {P : Point K × Point K}
    (inv : invariant a B P) (bit : Bool) : invariant a B (tick n d B P bit) := by
  obtain ⟨lp,rp,rel⟩ := inv
  have good : alive (addDiff B P.1 P.2) := diff_alive two curve hs ht lp rp rel
  cases bit
  · exact ⟨dbl_alive two curve h lp, good, advance_relation h B P.1 P.2 rel⟩
  · refine ⟨good,dbl_alive two curve h rp,?_⟩
    change relation a B (addDiff B P.1 P.2) (dbl n d P.2) = 0
    rw [symm_relation,symm_diff]
    apply advance_relation h
    rw [symm_relation]
    exact rel

theorem fold_ok (two : (2 : K) ≠ 0) (curve : regular a) (h : ratio a n d)
    {B : Point K} (hs : B.1 ≠ 0) (ht : B.2 ≠ 0) (bs : List Bool)
    (P : Point K × Point K) (inv : invariant a B P) :
    invariant a B (bs.foldl (tick n d B) P) := by
  induction bs generalizing P with
  | nil => exact inv
  | cons b bs ih =>
    rw [List.foldl_cons]
    exact ih _ (tick_ok two curve h hs ht inv b)

variable [DecidableEq K]

/-- Every nonzero scalar has a leading one and a tail. This result is
    independent of the bit length or the equality of parity and last bit. -/
theorem multiple_success (two : (2 : K) ≠ 0) (curve : regular a) (h : ratio a n d)
    {B : Point K} (valid : alive B) (bs : List Bool) (odd : Bool) :
    alive (multiple n d B bs odd).1 ∧ (multiple n d B bs odd).2 = true := by
  have al : alive (multiple n d B bs odd).1 := by
    unfold multiple
    dsimp only
    split
    · exact valid
    · rename_i ht
      split
      · cases odd
        · exact Or.inl one_ne_zero
        · exact valid
      · rename_i hs
        exact (fold_ok two curve h hs ht bs (B,dbl n d B)
          ⟨valid,dbl_alive two curve h valid,initial h B⟩).1
  refine ⟨al,?_⟩
  generalize he : (multiple n d B bs odd).1 = p at al
  change (!(decide ((multiple n d B bs odd).1.2 = 0) &&
             decide ((multiple n d B bs odd).1.1 = 0))) = true
  rw [he]
  rcases al with hx | hz
  · simp [hx]
  · simp [hz]

theorem infinity (n d x : K) (bs : List Bool) (odd : Bool) :
    (multiple n d (x,0) bs odd).1 = (x,0) := by simp [multiple]

theorem torsion (n d z : K) (nz : z ≠ 0) (bs : List Bool) (odd : Bool) :
    (multiple n d (0,z) bs odd).1 = if odd then (0,z) else (1,0) := by
  simp [multiple,nz]

#print axioms tick_ok
#print axioms fold_ok
#print axioms multiple_success
#print axioms infinity
#print axioms torsion
end Chord.Projective
