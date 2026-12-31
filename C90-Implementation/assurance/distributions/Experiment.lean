import Conditioning
import TaggedStreams

/-! Joint experiment for two independent bounded byte batches and an
    independent tagged ideal output table. The output is the complete
    list of inputs to a deterministic experiment, including both tables. -/
namespace Chord.Experiment
open Chord.RawBytes Chord.Counting Chord.Tapes Chord.DistributionProfile Chord.FO
open Chord.Conditioning Chord.Tagged Fintype
open scoped Classical
noncomputable section

variable {Ω Ψ A B Y : Type} [Fintype Ω] [Fintype Ψ] [Fintype A] [Fintype B] {p q : ℚ}

def join (f : Ω → Option A) (g : Ψ → Option B) (o : Ω × Ψ) : Option (A × B) :=
  (f o.1).bind (fun a => (g o.2).map (fun b => (a,b)))

theorem independent {f : Ω → Option A} {g : Ψ → Option B}
    (hf : UniformPart f p) (hg : UniformPart g q) : UniformPart (join f g) (p*q) := by
  rintro ⟨a,b⟩
  have t := mass_product f g (some a) (some b)
  rw [hf a,hg b] at t
  refine Eq.trans (same_event _ _ _ _ ?_) (Eq.trans t ?_)
  · intro o
    unfold join
    cases f o.1 <;> cases g o.2 <;> simp
  · rw [card_prod,Nat.cast_mul]
    ring

def checked (good : A → Bool) : Option A → Option (Rejection.Yes good)
  | none => none
  | some a => if hit : good a = true then some ⟨a,hit⟩ else none

omit [Fintype A] in
theorem checked_iff (good : A → Bool) (x : Option A) (a : Rejection.Yes good) :
    checked good x = some a ↔ x = some a.val := by
  cases x with
  | none => simp [checked]
  | some b =>
    by_cases h : good b = true
    · simp [checked,h,Subtype.ext_iff]
    · have ne : b ≠ a.val := by intro eq; exact h (eq.symm ▸ a.property)
      simp [checked,h,ne]

theorem uniform_of_conditional {f : Ω → Option A} (positive : 0 < p)
    (law : ∀ a, mass f (some a) / p = 1 / (card A : ℚ)) :
    UniformPart f p := by
  intro a
  rw [mul_comm]
  exact (div_eq_iff (ne_of_gt positive)).mp (law a)

variable (d : Params) (v : Valid d) (mask : Masked d)
variable {Γ : Type} [AddCommGroup Γ] (X : Action d.h Γ) (act : Tape d.n → Γ)

abbrev Keys := List.Vector (Block d.sw) 2
abbrev Messages := List.Vector (Block d.mw) 256
abbrev Hashes := GTable d.h d.n d.s × HTable d.h
abbrev Raw := Keys d × Messages d × Table d
abbrev Secret := Rejection.Yes (Spread.eligible X act)
abbrev Sample := Secret d X act × Msg d.h × Hashes d

def keyDraw (v : Valid d) (o : Keys d) : Option (Secret d X act) :=
  checked (Spread.eligible X act) (sampleKey d X act v o)

def oracleDraw (v : Valid d) (mask : Masked d) (o : Table d) := some (selected d v mask o)

def bounded (v : Valid d) (mask : Masked d) : Raw d → Option (Sample d X act) :=
  join (keyDraw d X act v) (join (sampleMessage d v) (oracleDraw d v mask))

def keyAbort : ℚ := mass (drawKey d X act) none
def msgAbort : ℚ := mass (drawMessage d) none
def success : ℚ := (1-keyAbort d X act)*(1-msgAbort d)

variable (distinct : Spread.LowDistinct X act)

theorem redundant_check (o : Keys d) :
    (keyDraw d X act v o).map Subtype.val = sampleKey d X act v o := by
  unfold keyDraw
  cases e : sampleKey d X act v o with
  | none => rfl
  | some a =>
    have t : Spread.eligible X act a = true := Rejection.first_eligible _ _ e
    simp [checked,t]

include v distinct in
theorem key_positive : 0 < 1-keyAbort d X act :=
  sub_pos.mpr (key_retry d X act v distinct).2.2

include v in
theorem msg_positive : 0 < 1-msgAbort d :=
  sub_pos.mpr (message_retry d v).2.2

include v distinct in
theorem live : 0 < success d X act :=
  mul_pos (key_positive d v X act distinct) (msg_positive d v)

include distinct in
theorem key_law : UniformPart (keyDraw d X act v) (1-keyAbort d X act) := by
  apply uniform_of_conditional (key_positive d v X act distinct)
  intro a
  have e : mass (keyDraw d X act v) (some a) =
      mass (sampleKey d X act v) (some a.val) :=
    same_event _ _ _ _ (fun o => checked_iff _ _ _)
  rw [e,key_mass]
  exact key_uniform d X act _ (of_decide_eq_true a.property)

theorem msg_law : UniformPart (sampleMessage d v) (1-msgAbort d) := by
  apply uniform_of_conditional (msg_positive d v)
  intro m
  rw [message_mass]
  exact message_uniform d v m

theorem oracle_law : UniformPart (oracleDraw d v mask) 1 := by
  intro pair
  have eq := tables d v mask id pair
  rw [mass_bijective _ Function.bijective_id] at eq
  rw [one_mul]
  exact Eq.trans (same_event _ _ _ _ (fun _ => ⟨Option.some.inj,congrArg some⟩)) eq

include distinct in
theorem joint : UniformPart (bounded d X act v mask) (success d X act) := by
  have rest := independent (msg_law d v) (oracle_law d v mask)
  rw [mul_one] at rest
  exact independent (key_law d v X act distinct) rest

include distinct in
/-- The conditional law for arbitrary views. In particular a view may
    compute both parties' outputs using the same sample and tables. -/
theorem ideal (view : Sample d X act → Y) (y : Y) :
    mass (fun o => (bounded d X act v mask o).map view) (some y) / success d X act =
      mass view y :=
  conditional (joint d v mask X act distinct) (live d v X act distinct) view y

theorem raw_exists : Nonempty (Raw d) := by
  let copies {α : Type} (a : α) (n : ℕ) : List.Vector α n :=
    ⟨List.replicate n a,List.length_replicate⟩
  exact ⟨copies (copies 0 d.sw) 2,copies (copies 0 d.mw) 256,fun _ => copies 0 d.gw⟩

include v distinct in
theorem sample_exists : Nonempty (Sample d X act) := by
  obtain ⟨a,ok⟩ := Spread.eligible_exists X act distinct v.nonempty
  have avail : Nonempty (Secret d X act) := ⟨⟨a,ok⟩⟩
  infer_instance

include distinct in
theorem retry : mass (bounded d X act v mask) none = 1-success d X act := by
  have : Nonempty (Raw d) := raw_exists d
  have : Nonempty (Sample d X act) := sample_exists d v X act distinct
  exact abort (joint d v mask X act distinct)

include distinct in
theorem distance : TVEq (bounded d X act v mask) some (1-success d X act) := by
  have : Nonempty (Raw d) := raw_exists d
  have : Nonempty (Sample d X act) := sample_exists d v X act distinct
  exact variation (joint d v mask X act distinct)

include v distinct in
theorem exact_error :
    1-success d X act =
      1-(1-(mass (Spread.pub X act) 0)^2)*
        (1-(((d.L-MessageDraw.size d.h : ℕ) : ℚ)/d.L)^256) := by
  rw [success,keyAbort,msgAbort,(key_retry d X act v distinct).1,(message_retry d v).1]

include v distinct in
theorem error_bound :
    1-success d X act ≤ (1 / (2^d.n : ℚ))^2 + (1/2 : ℚ)^256 := by
  have pos : 0 ≤ keyAbort d X act * msgAbort d :=
    mul_nonneg (div_nonneg (Nat.cast_nonneg _) (Nat.cast_nonneg _))
      (div_nonneg (Nat.cast_nonneg _) (Nat.cast_nonneg _))
  apply le_trans _ (add_le_add (key_retry d X act v distinct).2.1 (message_retry d v).2.1)
  change 1-((1-keyAbort d X act)*(1-msgAbort d)) ≤ keyAbort d X act + msgAbort d
  linarith

include distinct in
theorem observation (view : Option (Sample d X act) → Y) :
    TVLe (fun o => view (bounded d X act v mask o))
      (fun a => view (some a)) (1-success d X act) :=
  process (distance d v mask X act distinct).1 view

include distinct in
/-- Additional error is charged on the same raw input space. In
    particular, agreement must hold outside a declared exceptional set.
    No estimate for its probability is postulated here. -/
theorem with_exceptions (view : Option (Sample d X act) → Y)
    (actual : Raw d → Y) (bad : Raw d → Bool)
    (agree : ∀ o, bad o = false → actual o = view (bounded d X act v mask o)) :
    TVLe actual (fun a => view (some a))
      (mass bad true + ((1 / (2^d.n : ℚ))^2 + (1/2 : ℚ)^256)) := by
  intro test
  have t := triangle (coupled _ _ bad agree) (observation d v mask X act distinct view)
  exact (t test).trans (add_le_add le_rfl (error_bound d v X act distinct))

include distinct in
/-- Additional independent uniform coins may be consumed by an action
    evaluator. Outside the exceptional set, they do not affect its
    output. The probability of failure can depend on all inputs. -/
theorem action_coins [Nonempty Ω] (view : Option (Sample d X act) → Y)
    (actual : Raw d × Ω → Y) (bad : Raw d × Ω → Bool)
    (agree : ∀ o, bad o = false → actual o = view (bounded d X act v mask o.1)) :
    TVLe actual (fun a => view (some a))
      (mass bad true + ((1 / (2^d.n : ℚ))^2 + (1/2 : ℚ)^256)) := by
  let base := fun o => view (bounded d X act v mask o)
  have reduced : TVLe (fun o : Raw d × Ω => base o.1)
      (fun a => view (some a)) (1-success d X act) := by
    intro test
    rw [mass_project (fun o => test (base o))]
    exact observation d v mask X act distinct view test
  intro test
  have t := triangle (coupled _ _ bad agree) reduced
  exact (t test).trans (add_le_add le_rfl (error_bound d v X act distinct))

#print axioms action_coins
#print axioms raw_exists
#print axioms sample_exists
#print axioms retry
#print axioms distance
#print axioms exact_error
#print axioms error_bound
#print axioms observation
#print axioms with_exceptions
#print axioms independent
#print axioms checked_iff
#print axioms uniform_of_conditional
#print axioms redundant_check
#print axioms key_positive
#print axioms msg_positive
#print axioms live
#print axioms key_law
#print axioms msg_law
#print axioms oracle_law
#print axioms joint
#print axioms ideal
end
end Chord.Experiment
