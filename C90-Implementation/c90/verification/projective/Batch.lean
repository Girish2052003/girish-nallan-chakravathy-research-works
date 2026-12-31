import Ladder
import Carriers
namespace Chord.Projective
open Chord.Carriers Chord.Extracted

variable {K : Type} [Field K]

theorem powerLoop_ok (ell : ℕ) (b t : K) :
    powerLoop t b ell = t * b^ell := by
  induction ell using Nat.strong_induction_on generalizing b t with
  | h ell ih =>
    rw [powerLoop]
    by_cases hz : ell = 0
    · simp [hz]
    rw [dif_neg hz]
    dsimp only
    rw [ih _ (show ell/2 < ell by omega)]
    have hb : (if ell / 2 = 0 then b else b ^ 2) ^ (ell / 2) = b^(2*(ell/2)) := by
      split
      · rename_i h; simp [h]
      · rw [pow_mul]
    rw [hb]
    split
    · rename_i ho
      rw [mul_assoc, ← pow_succ', show 2*(ell/2)+1 = ell by omega]
    · rename_i he
      rw [show 2*(ell/2) = ell by omega]

theorem term_ok (ell : ℕ) (b t : K) :
    term b ell t = t^8 * b^ell := by rw [term,powerLoop_ok]; ring

/-- 16 times this value divided by d^2 is the Montgomery discriminant. -/
def disc (F : Point K) := F.1 * (F.1-F.2)

theorem disc_ratio {a : K} {F : Point K} (h : ratio a F.1 F.2) :
    (a^2-4)*F.2^2 = (4:K)^2 * disc F := by
  have eq := h.2
  calc
    _ = ((a+2)*F.2)^2 - 4*F.2*((a+2)*F.2) := by ring
    _ = _ := by rw [← eq,disc]; ring

theorem update_value (F : Point K) (l : ℕ) (m u : K) :
    update F l m u = (u^8*F.1^l,u^8*F.1^l-m^8*(F.1-F.2)^l) := by
  simp only [update,term_ok]

theorem update_disc (F : Point K) (j : ℕ) (m u : K) :
    disc (update F (2*j+1) m u) = disc F * ((m*u)^4 * (disc F)^j)^2 := by
  simp only [update_value,disc,sub_sub_cancel, Nat.mul_comm 2 j, pow_succ, pow_mul, mul_pow]
  ring

structure Event (K : Type) where
  kernel : Point K
  pending : ℤ
  degree : ℕ
  minus : K
  plus : K

def candidate (F : Point K) (ev : Event K) := update F ev.degree ev.minus ev.plus

variable [DecidableEq K]
def slot (F : Point K) (ev : Event K) := commit F (candidate F ev) ev.kernel ev.pending

theorem slot_denom (F : Point K) (nz : F.2 ≠ 0) (ev : Event K) :
    (slot F ev).2 ≠ 0 := by
  unfold slot commit
  split
  · exact (by assumption : ev.pending ≠ 0 ∧ ev.kernel.2 ≠ 0 ∧ ev.kernel.1 ≠ 0 ∧
        (candidate F ev).2 ≠ 0).2.2.2
  · exact nz

theorem batch_denom (F : Point K) (nz : F.2 ≠ 0) (evs : List (Event K)) :
    (evs.foldl slot F).2 ≠ 0 := by
  induction evs generalizing F with
  | nil => exact nz
  | cons ev evs ih => exact ih _ (slot_denom F nz ev)

end Chord.Projective

namespace Chord.Projective
open Chord.Carriers Chord.Extracted
variable {p bits : ℕ}

/-- The final inverse cannot fail in a normalized batch even when
    every degree is skipped. No kernel assumptions are used. -/
theorem finish_batch (profile : Profile p bits) (n : ZMod p)
    (evs : List (Event (ZMod p))) (bs : List Bool) (repr : asNat bs 0 = p-2) :
    letI : Fact p.Prime := ⟨profile.prime⟩
    let F := evs.foldl slot (n,(1 : ZMod p))
    F.2 ≠ 0 ∧ F.2 * runPow F.2 bs 1 = 1 ∧
    4*F.1 = (4*F.1*runPow F.2 bs 1 - 2 + 2)*F.2 := by
  letI : Fact p.Prime := ⟨profile.prime⟩
  let F := evs.foldl slot (n,(1 : ZMod p))
  have ok : F.2 ≠ 0 := batch_denom (n,1) one_ne_zero evs
  have inv := inv_success profile F.2 ok bs repr
  refine ⟨ok,inv,?_⟩
  change 4*F.1 = (4*F.1*runPow F.2 bs 1 - 2 + 2)*F.2
  rw [sub_add_cancel, mul_assoc (4*F.1), mul_comm _ F.2, inv, mul_one]

#print axioms powerLoop_ok
#print axioms term_ok
#print axioms disc_ratio
#print axioms update_value
#print axioms update_disc
#print axioms slot_denom
#print axioms batch_denom
#print axioms finish_batch
end Chord.Projective
