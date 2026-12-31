import VerifiedInputs
import KeyCoupling
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity.Basic

/-! Conditional numerical instantiation of the one-way branch of
    Hövelmanns, Hülsing and Majenz, Corollary 2. The external inequality
    is a named hypothesis. Its game reduction is not proved in this file. -/
namespace Chord.HHM
open Chord.Verified Chord.DistributionProfile Chord.Tapes
open scoped Classical
noncomputable section

/-- Query counts, and combined G/H query depth and width. -/
structure Queries where
  qG : ℕ
  qH : ℕ
  qD : ℕ
  depth : ℕ
  width : ℕ

namespace Queries
def hashCalls (q : Queries) := q.qG+q.qH
def simulationCalls (q : Queries) := q.hashCalls+q.qD
def rounds (q : Queries) := q.depth+q.qD
def noDec (q : Queries) : Queries := {q with qD := 0}
structure Within (p q : Queries) : Prop where
  G : p.qG ≤ q.qG
  H : p.qH ≤ q.qH
  D : p.qD ≤ q.qD
  depth : p.depth ≤ q.depth
  width : p.width ≤ q.width
end Queries

variable {p q : Queries} {a b σ τ δ ε win η : ℝ}

theorem accounting (q : Queries) :
    q.simulationCalls = q.qG+q.qH+q.qD ∧ q.rounds = q.depth+q.qD := ⟨rfl,rfl⟩

theorem calls_mono (h : p.Within q) : p.simulationCalls ≤ q.simulationCalls :=
  Nat.add_le_add (Nat.add_le_add h.G h.H) h.D

theorem rounds_mono (h : p.Within q) : p.rounds ≤ q.rounds := Nat.add_le_add h.depth h.D

theorem noDec_smaller (q : Queries) : (q.noDec).Within q :=
  ⟨le_rfl,le_rfl,Nat.zero_le _,le_rfl,le_rfl⟩

/-- Count of quotient slots on the reserved 8n-slot schedule for a
    single forward mathematical encryption, which evaluates three actions.
    This count is not a gate count or an implementation cost bound. -/
theorem forward_slots (n : ℕ) : 3*(8*n) = 24*n := by rw [← Nat.mul_assoc]

def bias (win : ℝ) := |win - 1/2|
def cap (x : ℝ) := min (1/2) x

theorem bias_le_half (lo : 0 ≤ win) (hi : win ≤ 1) : bias win ≤ 1/2 := by
  rw [bias,abs_le]
  constructor <;> linarith

theorem cap_valid (lo : 0 ≤ win) (hi : win ≤ 1) (bound : bias win ≤ a) :
    bias win ≤ cap a := le_min (bias_le_half lo hi) bound

theorem cap_mono (h : a ≤ b) : cap a ≤ cap b := min_le_min le_rfl h

/-- Exact conversion of a finite experiment's bias to the real-valued
    bias convention used in the displayed inequalities. -/
theorem finite_bias {A : Type} [Fintype A] (real random : A → Bool) :
    bias ((((Counting.mass real true + Counting.mass random false) / 2 : ℚ) : ℝ)) =
    (KeyCoupling.bias real random : ℝ) := by
  rw [bias,KeyCoupling.bias,Rat.cast_abs,Rat.cast_sub,Rat.cast_div (1:ℚ),
    Rat.cast_one,Rat.cast_ofNat]

def errorCap (t : ℕ) : ℝ := 1 / 2^(4*t)

theorem errorCap_pos (t : ℕ) : 0 < errorCap t := by unfold errorCap; positivity

theorem errorCap_antitone {t t' : ℕ} (h : t ≤ t') : errorCap t' ≤ errorCap t :=
  one_div_le_one_div_of_le (by positivity)
    (pow_le_pow_right₀ (by norm_num : (1:ℝ) ≤ 2) (Nat.mul_le_mul_left 4 h))

def classicalRaw (q : Queries) (ow point failure : ℝ) : ℝ :=
  ((q.simulationCalls : ℝ) + 1)*ow + (2*q.qD)*point + ((q.qD : ℝ)+1)*failure

def classical (q : Queries) (t : ℕ) (η : ℝ) : ℝ :=
  ((q.qG : ℝ)+q.qH+q.qD+1)*η + (2*q.qD)*(1/2^(4*t))

theorem classical_raw_mono (h : p.Within q) (a0 : 0 ≤ a) (ab : a ≤ b)
    (σ0 : 0 ≤ σ) (st : σ ≤ τ) (δ0 : 0 ≤ δ) (de : δ ≤ ε) :
    classicalRaw p a σ δ ≤ classicalRaw q b τ ε := by
  unfold classicalRaw
  have hd : (p.qD : ℝ) ≤ q.qD := Nat.cast_le.mpr h.D
  have hc : (p.simulationCalls : ℝ) ≤ q.simulationCalls := Nat.cast_le.mpr (calls_mono h)
  exact add_le_add
    (add_le_add (mul_le_mul (add_le_add hc le_rfl) ab a0 (by positivity))
      (mul_le_mul (mul_le_mul_of_nonneg_left hd (by positivity)) st σ0 (by positivity)))
    (mul_le_mul (add_le_add hd le_rfl) de δ0 (by positivity))

theorem classical_zero (q : Queries) (t : ℕ) (η : ℝ) :
    classicalRaw q η (errorCap t) 0 = classical q t η := by
  simp only [classicalRaw,Queries.simulationCalls,Queries.hashCalls,Nat.cast_add,
    errorCap,mul_zero,add_zero,classical]

theorem classical_mono (h : p.Within q) (a0 : 0 ≤ a) (ab : a ≤ b)
    {t t' : ℕ} (stronger : t ≤ t') :
    classical p t' a ≤ classical q t b := by
  rw [← classical_zero,← classical_zero]
  exact classical_raw_mono h a0 ab (le_of_lt (errorCap_pos _)) (errorCap_antitone stronger)
    le_rfl le_rfl

theorem classical_cpa_formula (q : Queries) (t : ℕ) (η : ℝ) :
    classical q.noDec t η = ((q.qG : ℝ)+q.qH+1)*η := by
  simp [classical,Queries.noDec]

/-- If two independent numerical upper bounds on total one-way success
    were provided, either bound can be used, or their minimum. -/
theorem two_caps (c e : ℝ) (hc : a ≤ c) (he : a ≤ 4*e) : a ≤ min c (4*e) :=
  le_min hc he

variable (d : Params) {Γ : Type} [AddCommGroup Γ]
variable (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)

/-- External Corollary 2 inequality for one fixed game and the one-way
    success value at the reduction's resource budget. Positive qH is a
    prerequisite. Point and failure allowances are universally quantified. -/
def ClassicalCitation (q : Queries) (win ow : ℝ) : Prop :=
  0 < q.qH → Inputs d X act valid →
  ∀ σ δ : ℝ, 0 ≤ σ → 0 ≤ δ → PointBound d X act σ → FailBound d X act valid δ →
    bias win ≤ classicalRaw q ow σ δ

variable (profile : Valid d) (distinct : Spread.LowDistinct X act)
  (complete : ∀ t, valid (public X (act t)) = true)

include profile distinct complete in
theorem classical_cca (positive : 0 < q.qH) (source : ClassicalCitation d X act valid q win a)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ classical q d.t η := by
  have result := source positive (inputs d X act valid profile distinct complete)
    (errorCap d.t) 0 (le_of_lt (errorCap_pos _)) le_rfl (point d X act profile distinct)
    (noFailure d X act valid profile complete)
  rw [classical_zero] at result
  exact result.trans (classical_mono ⟨le_rfl,le_rfl,le_rfl,le_rfl,le_rfl⟩ ow0 owCap le_rfl)

include profile distinct complete in
theorem classical_cpa (positive : 0 < q.qH)
    (source : ClassicalCitation d X act valid q.noDec win a)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ ((q.qG : ℝ)+q.qH+1)*η := by
  rw [← classical_cpa_formula q d.t]
  exact classical_cca d X act valid profile distinct complete positive source ow0 owCap

include profile distinct complete in
theorem classical_capped (positive : 0 < q.qH)
    (source : ClassicalCitation d X act valid q win a) (lo : 0 ≤ win) (hi : win ≤ 1)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ cap (classical q d.t η) :=
  cap_valid lo hi (classical_cca d X act valid profile distinct complete positive source ow0 owCap)

#print axioms accounting
#print axioms calls_mono
#print axioms rounds_mono
#print axioms noDec_smaller
#print axioms forward_slots
#print axioms bias_le_half
#print axioms cap_valid
#print axioms cap_mono
#print axioms finite_bias
#print axioms errorCap_pos
#print axioms errorCap_antitone
#print axioms classical_raw_mono
#print axioms classical_zero
#print axioms classical_mono
#print axioms classical_cpa_formula
#print axioms two_caps
#print axioms classical_cca
#print axioms classical_cpa
#print axioms classical_capped
end
end Chord.HHM
