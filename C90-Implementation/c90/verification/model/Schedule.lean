import Chord
import Mathlib.Algebra.BigOperators.Group.Finset.Piecewise
import Mathlib.Algebra.BigOperators.Group.Finset.Basic

/-! Masked signed updates, over arbitrary sequences of availability bits.
   This reconstruction contains the scheduling and state semantics used by
   the projective action proofs. -/
namespace Chord.C90.Schedule
variable {Γ : Type} [AddCommGroup Γ] {n h : ℕ}

def signBit (e : ℤ) := (e % 65536) / 32768

theorem sign_spec (e : ℤ) (lo : -8 ≤ e) (hi : e ≤ 7) :
    signBit e = if e < 0 then 1 else 0 := by
  unfold signBit
  split <;> omega

/-- Availability encodes the public slot's three tests on X,Z,d. -/
def delta (e : ℤ) (available : Bool) :=
  if e ≠ 0 ∧ available then 1 - 2*signBit e else 0

theorem remaining_bounds (e : ℤ) (lo : -8 ≤ e) (hi : e ≤ 7) (avail : Bool) :
    -8 ≤ e - delta e avail ∧ e - delta e avail ≤ 7 ∧
    (e - delta e avail).natAbs = e.natAbs - (if e ≠ 0 ∧ avail then 1 else 0) := by
  unfold delta
  rw [sign_spec e lo hi]
  split_ifs <;> omega

abbrev Trace (n : ℕ) := List (Fin n × Bool)
abbrev State (Γ : Type) (n : ℕ) := Γ × (Fin n → ℤ)

variable (degree : Fin n → Γ)

def total (s : State Γ n) : Γ := s.1 + ∑ i, s.2 i • degree i

def advance (s : State Γ n) (slot : Fin n × Bool) : State Γ n :=
  let d := delta (s.2 slot.1) slot.2
  (s.1 + d • degree slot.1,
   fun j => s.2 j - (if slot.1 = j then d else 0))

theorem total_step (s : State Γ n) (slot : Fin n × Bool) :
    total degree (advance degree s slot) = total degree s := by
  simp only [total, advance, sub_zsmul]
  rw [Finset.sum_add_distrib, Finset.sum_neg_distrib]
  simp [ite_smul]
  abel

def InRange (s : State Γ n) : Prop := ∀ j, -8 ≤ s.2 j ∧ s.2 j ≤ 7

theorem step_range (s : State Γ n) (r : InRange s) (slot : Fin n × Bool) :
    InRange (advance degree s slot) := by
  intro j
  simp only [advance]
  by_cases e : slot.1 = j
  · rw [if_pos e, e]
    have hr := remaining_bounds (s.2 j) (r j).1 (r j).2 slot.2
    exact ⟨hr.1, hr.2.1⟩
  · simpa only [if_neg e, sub_zero] using r j

theorem trace_spec (trace : Trace n) (s : State Γ n) (r : InRange s) :
    total degree (trace.foldl (advance degree) s) = total degree s ∧
    InRange (trace.foldl (advance degree) s) := by
  induction trace generalizing s with
  | nil => exact ⟨rfl,r⟩
  | cons slot rest ih =>
    rw [List.foldl_cons]
    obtain ⟨eq,b⟩ := ih (advance degree s slot) (step_range degree s r slot)
    exact ⟨eq.trans (total_step degree s slot), b⟩

def close (s : State Γ n) (arithmetic : Bool) : Option Γ :=
  if arithmetic ∧ ∀ j, s.2 j = 0 then some s.1 else none

theorem success (trace : Trace n) (s : State Γ n) (r : InRange s)
    (arithmetic : Bool) (out : Γ)
    (done : close (trace.foldl (advance degree) s) arithmetic = some out) :
    out = total degree s := by
  obtain ⟨eq,_⟩ := trace_spec degree trace s r
  unfold close at done
  split at done
  · rename_i ok
    rw [← eq, ← Option.some.inj done]
    simp [total, ok.2]
  · contradiction

omit [AddCommGroup Γ] in
theorem exhausted (s : State Γ n) (arithmetic : Bool) :
    close s arithmetic = none ↔ arithmetic = false ∨ ∃ j, s.2 j ≠ 0 := by
  by_cases h : arithmetic = true ∧ ∀ j, s.2 j = 0
  · simp [close, h, h.1, h.2]
  · rw [close, if_neg h]
    simp only [true_iff]
    cases arithmetic <;> simp_all

/-- Lifting the trace from a base-orbit coefficient with offset g.
    Each selected quotient is interpreted as adding its signed degree.
    The group-action interface supplies that semantic contract. -/
theorem acted (X : Action h Γ) (g : Γ) (trace : Trace n) (e : Fin n → ℤ)
    (bounds : ∀ i, -8 ≤ e i ∧ e i ≤ 7) (arithmetic : Bool) (out : Γ)
    (done : close (trace.foldl (advance degree) (g,e)) arithmetic = some out) :
    X.A out = X.act (∑ i, e i • degree i) (X.A g) := by
  rw [success degree trace (g,e) bounds arithmetic out done, total, X.comp]
  simp [add_comm]

#print axioms sign_spec
#print axioms remaining_bounds
#print axioms total_step
#print axioms step_range
#print axioms trace_spec
#print axioms success
#print axioms exhausted
#print axioms acted
end Chord.C90.Schedule
