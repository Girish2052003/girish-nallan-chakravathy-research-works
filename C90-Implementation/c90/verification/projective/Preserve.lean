import Batch
namespace Chord.Projective
open Chord.Carriers Chord.Extracted
variable {p : ℕ} [Fact p.Prime]

theorem two_ne (m : p % 4 = 3) : (2 : ZMod p) ≠ 0 := by
  have eq : ((2 : ℕ) : ZMod p).val = 2 := ZMod.val_cast_of_lt (by omega)
  intro e
  rw [Nat.cast_ofNat,e,ZMod.val_zero] at eq
  contradiction

theorem nonsq_ne {x : ZMod p} (m : p % 4 = 3) (test : chi x = -1) : x ≠ 0 := by
  intro e
  exact nonsquare m _ test 0 (by rw [e]; ring)

theorem regular_of_test {a : ZMod p} (m : p % 4 = 3)
    (test : chi (a^2-4) = -1) : regular a := by
  have nz := nonsq_ne m test
  rw [show a^2-4 = (a+2)*(a-2) by ring] at nz
  exact ⟨left_ne_zero_of_mul nz,right_ne_zero_of_mul nz⟩

theorem scale_chi (m : p % 4 = 3) (x y : ZMod p) (ny : y ≠ 0) :
    chi (x*y^2) = chi x := by
  have sq := square_chi m y ny
  unfold chi at sq ⊢
  rw [mul_pow,sq,mul_one]

theorem ratio_chi (m : p % 4 = 3) {a : ZMod p} {F : Point (ZMod p)}
    (h : ratio a F.1 F.2) : chi (a^2-4) = chi (disc F) := by
  rw [← scale_chi m (a^2-4) _ h.1, disc_ratio h, mul_comm, scale_chi m _ _ (four_ne (two_ne m))]

def validFrame (F : Point (ZMod p)) := F.2 ≠ 0 ∧ chi (disc F) = -1

/-- Only steps with an active exponent and a finite nonzero kernel
    require a property of the kernel products. -/
def usable (ev : Event (ZMod p)) : Prop :=
  ev.pending ≠ 0 → ev.kernel.2 ≠ 0 → ev.kernel.1 ≠ 0 →
    (∃ j, ev.degree = 2*j+1) ∧ ev.minus * ev.plus ≠ 0

theorem candidate_ok (m : p % 4 = 3) {F : Point (ZMod p)}
    (ok : validFrame F) {ev : Event (ZMod p)}
    (odd : ∃ j, ev.degree = 2*j+1) (nz : ev.minus * ev.plus ≠ 0) :
    validFrame (candidate F ev) := by
  obtain ⟨j,eq⟩ := odd
  have test : chi (disc (candidate F ev)) = -1 := by
    rw [candidate,eq,update_disc,scale_chi m _ _ (mul_ne_zero
      (pow_ne_zero _ nz) (pow_ne_zero _ (nonsq_ne m ok.2)))]
    exact ok.2
  refine ⟨?_,test⟩
  intro e
  apply nonsquare m _ test (candidate F ev).1
  rw [disc,e,sub_zero,sq]

theorem slot_ok (m : p % 4 = 3) {F : Point (ZMod p)}
    (ok : validFrame F) {ev : Event (ZMod p)} (valid : usable ev) :
    validFrame (slot F ev) ∧
    (ev.pending ≠ 0 → ev.kernel.2 ≠ 0 → ev.kernel.1 ≠ 0 →
      (candidate F ev).2 ≠ 0 ∧ slot F ev = candidate F ev) := by
  constructor
  · rw [slot,commit]
    split
    · rename_i h
      obtain ⟨odd,nz⟩ := valid h.1 h.2.1 h.2.2.1
      exact candidate_ok m ok odd nz
    · exact ok
  · intro nonzero finite present
    obtain ⟨odd,nz⟩ := valid nonzero finite present
    have d := (candidate_ok m ok odd nz).1
    exact ⟨d, if_pos ⟨nonzero,finite,present,d⟩⟩

theorem all_steps (m : p % 4 = 3) (evs : List (Event (ZMod p)))
    (valid : ∀ ev ∈ evs, usable ev) (F : Point (ZMod p)) (ok : validFrame F) :
    validFrame (evs.foldl slot F) := by
  induction evs generalizing F with
  | nil => exact ok
  | cons ev evs ih =>
    rw [List.foldl_cons]
    exact ih (fun e mem => valid e (List.mem_cons_of_mem _ mem)) _
      (slot_ok m ok (valid ev (List.mem_cons_self ..))).1

theorem frame_multiple (m : p % 4 = 3) {F B : Point (ZMod p)} (ok : validFrame F)
    (valid : alive B) (bs : List Bool) (odd : Bool) :
    alive (multiple F.1 F.2 B bs odd).1 ∧ (multiple F.1 F.2 B bs odd).2 = true := by
  let a := 4 * F.1 / F.2 - 2
  have h : ratio a F.1 F.2 := by
    refine ⟨ok.1,?_⟩
    rw [show a = 4 * F.1 / F.2 - 2 from rfl,sub_add_cancel,div_mul_cancel₀ _ ok.1]
  exact multiple_success (two_ne m) (regular_of_test m ((ratio_chi m h).trans ok.2))
    h valid bs odd

#print axioms two_ne
#print axioms regular_of_test
#print axioms ratio_chi
#print axioms candidate_ok
#print axioms slot_ok
#print axioms all_steps
#print axioms frame_multiple
end Chord.Projective
