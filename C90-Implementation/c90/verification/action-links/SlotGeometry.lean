import KernelGeometry
import DegreeLaw

/-! A selected carrier killed by ell times its suffix. The readiness
    gate then agrees exactly with the nonvanishing test in the chart. -/
namespace Chord.ActionLinks.Geometry
open Chord.Abscissa Chord.Projective Chord.C90.ZWords
open Chord.Abscissa.Array (Digits)
open Chord.Affine (Chart)
open scoped Classical

variable {h ell a : ℕ} [Fact (2*h+1).Prime] {A B : R h}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {g : G}
variable {s : Frame (R h)} {e : ℤ}

def selectedCarrier (s : Frame (R h)) (e : ℤ) := if e < 0 then s.right else s.left

theorem suffix_kernel (setup : Parameters C s.f.1 s.f.2)
    (carrier : Rep C (selectedCarrier s e) g) (pos : 0 < a) (ell : ℕ) :
    Rep C (kernel s (visit a ell e)).1 (a • g) :=
  (evaluate_rep setup carrier pos).2

theorem live_kernel (setup : Parameters C s.f.1 s.f.2)
    (carrier : Rep C (selectedCarrier s e) g) (pos : 0 < a)
    (prime : Nat.Prime ell) (odd : ell%2 = 1) (killed : (ell*a) • g = 0) :
    let D := (kernel s (visit a ell e)).1
    D.2 ≠ 0 → D.1 ≠ 0 ∧ separated (kernelList s.f D ell) := by
  rw [Nat.mul_comm,mul_nsmul] at killed
  exact prime_kernel setup prime odd killed (suffix_kernel setup carrier pos ell)

theorem readiness (m : (2*h+1)%4 = 3) (valid : validFrame s.f)
    (setup : Parameters C s.f.1 s.f.2)
    (carrier : Rep C (selectedCarrier s e) g) (pos : 0 < a)
    (prime : Nat.Prime ell) (odd : ell%2 = 1) (killed : (ell*a) • g = 0) :
    readyBit s (visit a ell e) = true ↔ a • g ≠ 0 := by
  let v := visit a ell e
  let D := (kernel s v).1
  let ps := kernelList s.f D ell
  have rep := suffix_kernel setup carrier pos ell
  simp only [readyBit,decide_eq_true_eq]
  constructor
  · intro step
    exact mt rep.z_zero.mpr step.1
  · intro nz
    have finite : D.2 ≠ 0 := mt rep.z_zero.mp nz
    obtain ⟨x,sep⟩ := live_kernel setup carrier pos prime odd killed finite
    have d : ∃ j, (event D v ps).degree = 2*j+1 := by
      change ∃ j, ell=2*j+1
      exact ⟨ell/2, by omega⟩
    exact ⟨finite,x,(candidate_ok m valid d (factors_ne sep)).1⟩

theorem step_geometry (m : (2*h+1)%4 = 3) (ok : good s)
    (setup : Parameters C s.f.1 s.f.2)
    (carrier : Rep C (selectedCarrier s e) g) (pos : 0 < a)
    (prime : Nat.Prime ell) (odd : ell%2 = 1) (killed : (ell*a) • g = 0) :
    let v := visit a ell e
    (kernel s v).2 = true ∧ (strip s v s.left).2 = true ∧
    (strip s v s.right).2 = true ∧ good (takeStep s v) ∧
    (takeStep s v).f =
      if e ≠ 0 ∧ a • g ≠ 0 then Orbit.proposed s v else s.f := by
  let v := visit a ell e
  have pass := readiness m ok.1 setup carrier pos prime odd killed
  have hypo : hypotheses s v := by
    refine ⟨⟨ell/2,?_⟩,fun _ finite _ =>
      (live_kernel setup carrier pos prime odd killed finite).2⟩
    change ell = 2*(ell/2)+1
    omega
  obtain ⟨k,l,r⟩ := calls_ok m ok v
  refine ⟨k,l,r,step_ok m ok v hypo,?_⟩
  simp only [Orbit.commit_value,pass]
  rfl

variable {c : FieldCtx h} {S : Source.Triple} {xs : Digits}

theorem slot_order (k : Abscissa.Array.Constants c) (u : ULong c) (model : Models c S s)
    (valid : ValidDegree c ell) (prime : Nat.Prime ell) (w : Words c xs a)
    (lo : -8 ≤ e) (hi : e ≤ 7) (ok : good s) (setup : Parameters C s.f.1 s.f.2)
    (carrier : Rep C (selectedCarrier s e) g) (pos : 0 < a) (killed : (ell*a) • g = 0) :
    let out := ActionLinks.slot k S xs ell e
    let next := takeStep s (visit a ell e)
    Models c out.frame next ∧ good next ∧
    (out.ready = true ↔ a • g ≠ 0) ∧
    out.rem = e - (if e ≠ 0 ∧ a • g ≠ 0 then (if e < 0 then -1 else 1) else 0) := by
  have hit := slot_exact k u model valid w pos lo hi
  have m := c.spec.layout.2.2.2.2.1
  have goodNext := step_geometry m ok setup carrier pos prime valid.odd killed
  have ready := readiness m ok.1 setup carrier pos prime valid.odd killed
  refine ⟨hit.1,goodNext.2.2.2.1,hit.2.2.1.symm ▸ ready,?_⟩
  rw [hit.2.1]
  change e - C90.Schedule.delta e (readyBit s (visit a ell e)) = _
  simp only [C90.Schedule.delta,C90.Schedule.sign_spec e lo hi,ready]
  split_ifs <;> omega

#print axioms suffix_kernel
#print axioms live_kernel
#print axioms readiness
#print axioms step_geometry
#print axioms slot_order
end Chord.ActionLinks.Geometry
