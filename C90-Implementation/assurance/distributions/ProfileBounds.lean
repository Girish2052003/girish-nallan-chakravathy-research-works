import HHMQuantum

/-! Conditional CCA/CPA statements specialized to each exact profile.
    The two external citations and the model-specific one-way caps
    remain hypotheses in each statement. -/
namespace Chord.HHM
open Chord.Verified Chord.DistributionProfile Chord.Tapes
open scoped Classical
noncomputable section

/-- Fixed numeric constants in the final display. γ and half are the
    exponents on the two spread terms. The two games have separate
    values for the winning probability and the one-way success. -/
structure Conclusions (d : Params) (γ half slots : ℕ) : Prop where
  profile : Valid d
  spreadExponent : d.n+d.s = γ+1
  squareRootExponent : γ = 2*half
  forwardSchedule : 3*(8*d.n) = slots
  classicalCCA : ∀ {Γ : Type} [AddCommGroup Γ]
    (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)
    (q : Queries) (win ow η : ℝ),
    Spread.LowDistinct X act → (∀ t, valid (public X (act t)) = true) →
    0 < q.qH → ClassicalCitation d X act valid q win ow → 0 ≤ ow → ow ≤ η →
    bias win ≤ ((q.qG:ℝ)+q.qH+q.qD+1)*η + (2*q.qD)*(1/2^γ)
  quantumCCA : ∀ {Γ : Type} [AddCommGroup Γ]
    (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)
    (q : Queries) (win ow η : ℝ),
    Spread.LowDistinct X act → (∀ t, valid (public X (act t)) = true) →
    0 < q.qH → QuantumCitation d X act valid q win ow → 0 ≤ ow → ow ≤ η →
    bias win ≤ 8*((q.depth:ℝ)+q.qD)*Real.sqrt (q.width*η) +
      24*q.qD*((q.qG:ℝ)+4*q.qD)*(1/2^half)
  classicalCPA : ∀ {Γ : Type} [AddCommGroup Γ]
    (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)
    (q : Queries) (win ow η : ℝ),
    Spread.LowDistinct X act → (∀ t, valid (public X (act t)) = true) →
    0 < q.qH → ClassicalCitation d X act valid q.noDec win ow → 0 ≤ ow → ow ≤ η →
    bias win ≤ ((q.qG:ℝ)+q.qH+1)*η
  quantumCPA : ∀ {Γ : Type} [AddCommGroup Γ]
    (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)
    (q : Queries) (win ow η : ℝ),
    Spread.LowDistinct X act → (∀ t, valid (public X (act t)) = true) →
    0 < q.qH → QuantumCitation d X act valid q.noDec win ow → 0 ≤ ow → ow ≤ η →
    bias win ≤ 8*q.depth*Real.sqrt (q.width*η)

theorem specialize (d : Params) (profile : Valid d) :
    Conclusions d (4*d.t) (2*d.t) (24*d.n) where
  profile := profile
  spreadExponent := profile.budget
  squareRootExponent := by omega
  forwardSchedule := forward_slots _
  classicalCCA := by
    intro Γ _ X act valid q win ow η distinct complete positive source ow0 cap
    exact classical_cca d X act valid profile distinct complete positive source ow0 cap
  quantumCCA := by
    intro Γ _ X act valid q win ow η distinct complete positive source ow0 cap
    exact quantum_cca d X act valid profile distinct complete positive source ow0 cap
  classicalCPA := by
    intro Γ _ X act valid q win ow η distinct complete positive source ow0 cap
    exact classical_cpa d X act valid profile distinct complete positive source ow0 cap
  quantumCPA := by
    intro Γ _ X act valid q win ow η distinct complete positive source ow0 cap
    exact quantum_cpa d X act valid profile distinct complete positive source ow0 cap

theorem profile128 : Conclusions p128 512 256 1800 := specialize p128 valid128
theorem profile192 : Conclusions p192 768 384 2496 := specialize p192 valid192
theorem profile256 : Conclusions p256 1024 512 3144 := specialize p256 valid256

#print axioms specialize
#print axioms profile128
#print axioms profile192
#print axioms profile256
end
end Chord.HHM
