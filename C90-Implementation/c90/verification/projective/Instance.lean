import Steps

namespace Chord.Projective
open Chord.Carriers Chord.Extracted Chord.Certificates

variable {h bits : ℕ} [Fact (2*h+1).Prime]

/-- Initial projective coefficient, then the two ordered input carriers.
    A choice of order covers both outcomes of the orientation swap. -/
def carriersFrame (a r : R h) (swap : Bool) : Frame (R h) :=
  let x := first a r
  let z := denom a r
  let P := (x*z,z)
  let Q := ((-a-x)*z,z)
  ⟨start_curve a, if swap then Q else P, if swap then P else Q⟩

def prepare (s : Frame (R h)) (tail : List Bool) (odd : Bool) : Frame (R h) :=
  ⟨s.f, (multiple s.f.1 s.f.2 s.left tail odd).1,
        (multiple s.f.1 s.f.2 s.right tail odd).1⟩

theorem initial_frame (c : Profile (2*h+1) bits) (raw : ℕ) {a : R h}
    (valid : chi (a^2-4) = -1) (swap : Bool) :
    good (carriersFrame a (param (2*h+1) bits raw) swap) := by
  let r := param (2*h+1) bits raw
  have inv : ratio a (start_curve a).1 (start_curve a).2 := ⟨one_ne_zero,start_value a⟩
  have ok : validFrame (start_curve a) := ⟨inv.1, (ratio_chi c.mod4 inv).symm.trans valid⟩
  obtain ⟨l,u⟩ := parameter_range c raw
  have nz : denom a r ≠ 0 := (carrier_pair c.mod4 a r valid l u).1
  cases swap <;> exact ⟨ok,Or.inr nz,Or.inr nz⟩

def cofactorFlags (s : Frame (R h)) (tail : List Bool) (odd : Bool) :=
  (multiple s.f.1 s.f.2 s.left tail odd).2 = true ∧
  (multiple s.f.1 s.f.2 s.right tail odd).2 = true

theorem prepare_ok (c : Profile (2*h+1) bits) {s : Frame (R h)} (ok : good s)
    (tail : List Bool) (odd : Bool) :
    cofactorFlags s tail odd ∧ good (prepare s tail odd) := by
  obtain ⟨l,u⟩ := frame_multiple c.mod4 ok.1 ok.2.1 tail odd
  obtain ⟨r,v⟩ := frame_multiple c.mod4 ok.1 ok.2.2 tail odd
  exact ⟨⟨u,v⟩,ok.1,l,r⟩

def normalize (F : Point (R h)) (bs : List Bool) :=
  finish_curve F.1 F.2 (fun x => runPow x bs 1)

theorem normalized (c : Profile (2*h+1) bits) {F : Point (R h)}
    (ok : validFrame F) (bs : List Bool) (repr : asNat bs 0 = 2*h+1-2) :
    F.2 * runPow F.2 bs 1 = 1 ∧ chi ((normalize F bs)^2-4) = -1 := by
  have inv := inv_success c F.2 ok.1 bs repr
  have eq : ratio (normalize F bs) F.1 F.2 := by
    refine ⟨ok.1,?_⟩
    calc
      _ = 4*F.1 * (F.2 * runPow F.2 bs 1) := by rw [inv,mul_one]
      _ = _ := by unfold normalize finish_curve; ring
  exact ⟨inv,(ratio_chi c.mod4 eq).trans ok.2⟩

def batchClaim (h bits : ℕ) [Fact (2*h+1).Prime] : Prop :=
  ∀ (a : R h) (raw : ℕ) (swap : Bool) (tail : List Bool) (odd : Bool)
    (vs : List Visit) (bs : List Bool),
    chi (a^2-4) = -1 → asNat bs 0 = 2*h+1-2 →
    let s := carriersFrame a (param (2*h+1) bits raw) swap
    let start := prepare s tail odd
    let last := (vs.foldl takeStep start).f
    geometry start vs →
      cofactorFlags s tail odd ∧ flags start vs ∧ last.2 ≠ 0 ∧
      last.2 * runPow last.2 bs 1 = 1 ∧ chi ((normalize last bs)^2-4) = -1

theorem batch_claim (c : Profile (2*h+1) bits) : batchClaim h bits := by
  intro a raw swap tail odd vs bs valid repr s start last geo
  have ok := initial_frame c raw valid swap
  obtain ⟨firstOK,goodStart⟩ := prepare_ok c ok tail odd
  obtain ⟨others,goodEnd⟩ := walk_ok c.mod4 start goodStart vs geo
  exact ⟨firstOK,others,goodEnd.1.1,normalized c goodEnd.1 bs repr⟩

/-- State the profile claims using the actual factor lists. -/
def atProfile (p bits : ℕ) : Prop :=
  ∃ prime : Fact (2*((p-1)/2)+1).Prime, 2*((p-1)/2)+1 = p ∧
    @batchClaim ((p-1)/2) bits prime

theorem specialize {p : ℕ} (c : Profile p bits) : atProfile p bits := by
  have eq : 2*((p-1)/2)+1 = p := by have := c.mod4; omega
  have d : Profile (2*((p-1)/2)+1) bits := eq.symm ▸ c
  letI : Fact (2*((p-1)/2)+1).Prime := ⟨d.prime⟩
  exact ⟨this,eq,batch_claim d⟩

theorem batch128 : atProfile (modulus factors128) 520 := specialize profile128
theorem batch192 : atProfile (modulus factors192) 777 := specialize profile192
theorem batch256 : atProfile (modulus factors256) 1030 := specialize profile256

#print axioms initial_frame
#print axioms prepare_ok
#print axioms normalized
#print axioms batch_claim
#print axioms batch128
#print axioms batch192
#print axioms batch256
end Chord.Projective
