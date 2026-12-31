import HHMClassical
import Mathlib.Data.Real.Sqrt

/-! Conditional numerical instantiation of the one-way branch of
    Hövelmanns, Hülsing and Majenz, Corollary 8. This file reasons
    over real numbers. Quantum states, coherent hash access and the
    compressed-oracle theorem remain outside the formal model. -/
namespace Chord.HHM
open Chord.Verified Chord.DistributionProfile Chord.Tapes
open scoped Classical
noncomputable section

variable {p q : Queries} {a b σ τ δ ε win η : ℝ}

/-- The source spread term uses qG alone together with 4*qD.
    The separate simulator query charge also includes qH. -/
def quantumRaw (q : Queries) (ow point failure : ℝ) : ℝ :=
  8*q.rounds * Real.sqrt (q.width*ow) +
  24*q.qD*((q.qG : ℝ)+4*q.qD) * Real.sqrt point + ((q.qD : ℝ)+1)*failure

def quantum (q : Queries) (t : ℕ) (η : ℝ) : ℝ :=
  8*((q.depth : ℝ)+q.qD) * Real.sqrt (q.width*η) +
  24*q.qD*((q.qG : ℝ)+4*q.qD) * (1/2^(2*t))

theorem sqrt_error (t : ℕ) : Real.sqrt (errorCap t) = 1 / (2:ℝ)^(2*t) := by
  apply (Real.sqrt_eq_iff_eq_sq (le_of_lt (errorCap_pos t)) (by positivity)).mpr
  rw [errorCap,div_pow,one_pow,← pow_mul,show 2*t*2 = 4*t by omega]

theorem quantum_raw_mono (h : p.Within q) (a0 : 0 ≤ a) (ab : a ≤ b)
    (st : σ ≤ τ) (δ0 : 0 ≤ δ) (de : δ ≤ ε) :
    quantumRaw p a σ δ ≤ quantumRaw q b τ ε := by
  have hd : (p.qD : ℝ) ≤ q.qD := Nat.cast_le.mpr h.D
  have hg : (p.qG : ℝ) ≤ q.qG := Nat.cast_le.mpr h.G
  have hr : (p.rounds : ℝ) ≤ q.rounds := Nat.cast_le.mpr (rounds_mono h)
  have hw : (p.width : ℝ) ≤ q.width := Nat.cast_le.mpr h.width
  have sx : Real.sqrt (p.width*a) ≤ Real.sqrt (q.width*b) :=
    Real.sqrt_le_sqrt (mul_le_mul hw ab a0 (Nat.cast_nonneg _))
  have qt : (24:ℝ)*p.qD*((p.qG:ℝ)+4*p.qD) ≤ 24*q.qD*((q.qG:ℝ)+4*q.qD) :=
    mul_le_mul (mul_le_mul_of_nonneg_left hd (by positivity))
      (add_le_add hg (mul_le_mul_of_nonneg_left hd (by positivity)))
      (by positivity) (by positivity)
  unfold quantumRaw
  exact add_le_add
    (add_le_add
      (mul_le_mul (mul_le_mul_of_nonneg_left hr (by positivity)) sx
        (Real.sqrt_nonneg _) (by positivity))
      (mul_le_mul qt (Real.sqrt_le_sqrt st) (Real.sqrt_nonneg _) (by positivity)))
    (mul_le_mul (add_le_add hd le_rfl) de δ0 (by positivity))

theorem quantum_zero (q : Queries) (t : ℕ) (η : ℝ) :
    quantumRaw q η (errorCap t) 0 = quantum q t η := by
  simp only [quantumRaw,Queries.rounds,Nat.cast_add,sqrt_error,mul_zero,add_zero,quantum]

theorem quantum_mono (h : p.Within q) (a0 : 0 ≤ a) (ab : a ≤ b)
    {t t' : ℕ} (stronger : t ≤ t') :
    quantum p t' a ≤ quantum q t b := by
  rw [← quantum_zero,← quantum_zero]
  exact quantum_raw_mono h a0 ab (errorCap_antitone stronger) le_rfl le_rfl

theorem quantum_cpa_formula (q : Queries) (t : ℕ) (η : ℝ) :
    quantum q.noDec t η = 8*q.depth * Real.sqrt (q.width*η) := by
  simp [quantum,Queries.noDec]

/-- With the separate hypothesis ow ≤ 4e, the factor four is inside
    the square root. No oriented one-way implication is assumed here. -/
theorem four_inside (q : Queries) (t : ℕ) (e : ℝ) :
    quantum q t (4*e) =
      8*((q.depth:ℝ)+q.qD) * Real.sqrt (q.width*(4*e)) +
      24*q.qD*((q.qG:ℝ)+4*q.qD) * (1/2^(2*t)) := rfl

variable (d : Params) {Γ : Type} [AddCommGroup Γ]
variable (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)

/-- External Corollary 8 inequality. This is the model with classical
    decapsulation and quantum access to the named hash oracles. -/
def QuantumCitation (q : Queries) (win ow : ℝ) : Prop :=
  0 < q.qH → Inputs d X act valid →
  ∀ σ δ : ℝ, 0 ≤ σ → 0 ≤ δ → PointBound d X act σ → FailBound d X act valid δ →
    bias win ≤ quantumRaw q ow σ δ

variable (profile : Valid d) (distinct : Spread.LowDistinct X act)
  (complete : ∀ t, valid (public X (act t)) = true)

include profile distinct complete in
theorem quantum_cca (positive : 0 < q.qH) (source : QuantumCitation d X act valid q win a)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ quantum q d.t η := by
  have result := source positive (inputs d X act valid profile distinct complete)
    (errorCap d.t) 0 (le_of_lt (errorCap_pos _)) le_rfl (point d X act profile distinct)
    (noFailure d X act valid profile complete)
  rw [quantum_zero] at result
  exact result.trans (quantum_mono ⟨le_rfl,le_rfl,le_rfl,le_rfl,le_rfl⟩ ow0 owCap le_rfl)

include profile distinct complete in
theorem quantum_cpa (positive : 0 < q.qH)
    (source : QuantumCitation d X act valid q.noDec win a)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ 8*q.depth * Real.sqrt (q.width*η) := by
  rw [← quantum_cpa_formula q d.t]
  exact quantum_cca d X act valid profile distinct complete positive source ow0 owCap

include profile distinct complete in
theorem quantum_capped (positive : 0 < q.qH)
    (source : QuantumCitation d X act valid q win a) (lo : 0 ≤ win) (hi : win ≤ 1)
    (ow0 : 0 ≤ a) (owCap : a ≤ η) : bias win ≤ cap (quantum q d.t η) :=
  cap_valid lo hi (quantum_cca d X act valid profile distinct complete positive source ow0 owCap)

include profile distinct complete in
theorem quantum_alternative (positive : 0 < q.qH)
    (source : QuantumCitation d X act valid q win a) (ow0 : 0 ≤ a)
    (alternative : a ≤ 4*ε) :
    bias win ≤ 8*((q.depth:ℝ)+q.qD) * Real.sqrt (q.width*(4*ε)) +
      24*q.qD*((q.qG:ℝ)+4*q.qD) * (1/2^(2*d.t)) :=
  quantum_cca d X act valid profile distinct complete positive source ow0 alternative

#print axioms sqrt_error
#print axioms quantum_raw_mono
#print axioms quantum_zero
#print axioms quantum_mono
#print axioms quantum_cpa_formula
#print axioms four_inside
#print axioms quantum_cca
#print axioms quantum_cpa
#print axioms quantum_capped
#print axioms quantum_alternative
end
end Chord.HHM
