import ActionEnd

/-! Conditional bridge to the action of Chord.lean. The hypothesis applies
    to individual quotient candidates on this exact path, with the live
    residual sign, only when all selection conditions hold. -/
namespace Chord.ActionLinks.Orbit
open Chord.C90.Schedule Chord.Projective
open Chord.C90.ZWords (FieldCtx)

variable {h n bits : ℕ} [Fact (2*h+1).Prime] {Γ : Type} [AddCommGroup Γ]
variable (X : Action h Γ) (degree : Fin n → Γ)

def proposed (s : Frame (R h)) (v : Visit) :=
  let B := (kernel s v).1
  candidate s.f (event B v (kernelList s.f B v.ell))

def Single (s : Frame (R h)) (v : Visit) (g : Γ) (i : Fin n) : Prop :=
  ratio (X.A g) s.f.1 s.f.2 → v.e ≠ 0 → readyBit s v = true →
    let d := if v.e < 0 then -degree i else degree i
    let F := proposed s v
    ratio (X.act d (X.A g)) F.1 F.2

theorem commit_value (s : Frame (R h)) (v : Visit) :
    (takeStep s v).f =
      if v.e ≠ 0 ∧ readyBit s v then proposed s v else s.f := by
  simp only [takeStep,Projective.slot,Projective.commit,event,readyBit,decide_eq_true_eq,proposed]

theorem single_preserves (s : Frame (R h)) (v : Visit) (x : State Γ n) (i : Fin n)
    (rng : InRange x) (live : v.e = x.2 i) (law : Single X degree s v x.1 i)
    (start : ratio (X.A x.1) s.f.1 s.f.2) :
    let y := advance degree x (i,readyBit s v)
    ratio (X.A y.1) (takeStep s v).f.1 (takeStep s v).f.2 := by
  have sign := sign_spec (x.2 i) (rng i).1 (rng i).2
  rw [← live] at sign
  simp only [advance,delta,← live,commit_value]
  by_cases ok : v.e ≠ 0 ∧ readyBit s v
  · have one := law start ok.1 ok.2
    have d : (1 - 2*signBit v.e) • degree i =
        if v.e < 0 then -degree i else degree i := by
      rw [sign]
      split
      · rw [show (1:ℤ)-2*1 = -1 by decide,neg_one_zsmul]
      · simp
    rw [if_pos ok,if_pos ok,d,add_comm x.1,← X.comp]
    exact one
  · rw [if_neg ok,if_neg ok,zero_smul,add_zero]
    exact start

def Steps : List (Fin n × Visit) → Frame (R h) → State Γ n → Prop
  | [], _, _ => True
  | (i,v)::vs, s, x =>
    let k := {v with e := x.2 i}
    Single X degree s k x.1 i ∧
      Steps vs (takeStep s k) (advance degree x (i,readyBit s k))

theorem execute_preserves (vs : List (Fin n × Visit)) (s : Frame (R h)) (x : State Γ n)
    (rng : InRange x) (laws : Steps X degree vs s x) (start : ratio (X.A x.1) s.f.1 s.f.2) :
    let r := execute degree vs s x
    InRange r.state ∧ ratio (X.A r.state.1) r.frame.f.1 r.frame.f.2 := by
  induction vs generalizing s x with
  | nil => exact ⟨rng,start⟩
  | cons iv vs ih =>
    obtain ⟨i,v⟩ := iv
    rw [Steps] at laws
    let k := {v with e := x.2 i}
    exact ih _ _ (step_range degree x rng (i,readyBit s k)) laws.2
      (single_preserves X degree s k x i rng rfl laws.1 start)

theorem normalized_ratio {c : FieldCtx h} {qs : List ℕ}
    (ctx : Context c qs bits) {a : R h} {F : Point (R h)} (r : ratio a F.1 F.2) :
    normalize F (invBits c) = a := by
  have inv := Carriers.inv_success ctx.profile _ r.1 _ (inv_schedule c)
  calc
    _ = (4*F.1)*Carriers.runPow F.2 (invBits c) 1 - 2 := by
      unfold Projective.normalize Extracted.finish_curve; ring
    _ = a := by rw [r.2,mul_assoc,inv,mul_one,add_sub_cancel_right]

def start (bits : ℕ) (b : Plan n) (a : R h) :=
  let s := carriersFrame a (Carriers.param (2*h+1) bits b.raw) b.swap
  Projective.prepare s b.tail b.odd

def Path (bits : ℕ) (powBits : List Bool) :
    List (Plan n) → R h → State Γ n → Prop
  | [], _, _ => True
  | b::bs, a, x =>
    let s := start bits b a
    let r := execute degree b.visits s x
    Steps X degree b.visits s x ∧ Path bits powBits bs (normalize r.frame.f powBits) r.state

theorem run_preserves {c : FieldCtx h} {qs : List ℕ} (ctx : Context c qs bits)
    (bs : List (Plan n)) (a : R h) (x : State Γ n) (rng : InRange x)
    (laws : Path X degree bits (invBits c) bs a x) (orbit : a = X.A x.1) :
    let r := run degree bits (invBits c) bs a x
    r.final = X.A r.state.1 := by
  induction bs generalizing a x with
  | nil => exact orbit
  | cons b bs ih =>
    rw [Path] at laws
    let s := start bits b a
    have initial : ratio (X.A x.1) s.f.1 s.f.2 := by
      rw [← orbit]
      exact ⟨one_ne_zero,Extracted.start_value a⟩
    obtain ⟨next,ok⟩ := execute_preserves X degree b.visits s x rng laws.1 initial
    exact ih _ _ next laws.2 (normalized_ratio ctx ok)

#print axioms commit_value
#print axioms single_preserves
#print axioms execute_preserves
#print axioms normalized_ratio
#print axioms run_preserves
end Chord.ActionLinks.Orbit
