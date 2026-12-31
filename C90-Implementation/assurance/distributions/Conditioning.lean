import FiniteLaw
import Mathlib.Data.Fintype.Sum
import Mathlib.Tactic.Linarith

/-! Exact conditioned laws and total variation for bounded samplers.
    Total variation is measured on events, i.e. by all Boolean tests. -/
namespace Chord.Conditioning
open Chord.Counting Fintype
open scoped Classical
noncomputable section

variable {Ω Ψ A B Y : Type} [Fintype Ω] [Fintype Ψ] [Fintype A]

omit [Fintype A] in
theorem same_event (f : Ω → A) (g : Ω → B) (a : A) (b : B)
    (event : ∀ o, f o = a ↔ g o = b) : mass f a = mass g b := by
  have eq := points_transport f a g b (Equiv.subtypeEquivRight event)
  rw [mass,eq,mass]

/-- Every successful input yielding y occurs once in the fiber of
    its successful sample. No finiteness condition on Y is required. -/
def splitFiber (f : Ω → Option A) (view : A → Y) (y : Y) :
    Fiber (fun o => (f o).map view) (some y) ≃
      Σ u : Fiber view y, Fiber f (some u.val) where
  toFun := fun u => by
    have ex : ∃ a, f u.val = some a ∧ view a = y := Option.map_eq_some_iff.mp u.property
    exact ⟨⟨ex.choose,ex.choose_spec.2⟩,⟨u.val,ex.choose_spec.1⟩⟩
  invFun := fun v => ⟨v.2.val,by dsimp only; rw [v.2.property]; exact congrArg some v.1.property⟩
  left_inv := fun _ => rfl
  right_inv := by
    rintro ⟨⟨a,ha⟩,⟨o,ho⟩⟩
    have ex : ∃ x, f o = some x ∧ view x = y := ⟨a,ho,ha⟩
    have eq : ex.choose = a := Option.some.inj (ex.choose_spec.1.symm.trans ho)
    apply Sigma.ext
    · exact Subtype.ext eq
    · apply (Subtype.heq_iff_coe_eq ?_).mpr
      · rfl
      · intro w
        change f w = some ex.choose ↔ f w = some a
        rw [eq]

theorem card_eq (f : Ω → Y) (y : Y) [Fintype (Fiber f y)] :
    card (Fiber f y) = points f y :=
  (count_via f y (Equiv.refl _)).symm

theorem map_mass (f : Ω → Option A) (view : A → Y) (y : Y) :
    mass (fun o => (f o).map view) (some y) =
      ∑ u : Fiber view y, mass f (some u.val) := by
  rw [mass,count_via _ _ (splitFiber f view y),card_sigma,Nat.cast_sum,div_eq_mul_inv,Finset.sum_mul]
  simp only [mass,card_eq,div_eq_mul_inv]

/-- This predicate determines the entire successful part of a sampler.
    It does not silently re-normalize the abort outcome. -/
def UniformPart (f : Ω → Option A) (p : ℚ) : Prop :=
  ∀ a, mass f (some a) = p * (1 / (card A : ℚ))

variable {f : Ω → Option A} {p : ℚ}
variable (law : UniformPart f p)

include law in
theorem map_success (view : A → Y) (y : Y) :
    mass (fun o => (f o).map view) (some y) = p * mass view y := by
  rw [map_mass]
  simp only [law _,Finset.sum_const,Finset.card_univ,nsmul_eq_mul]
  rw [mass,points]
  ring

include law in
theorem conditional (positive : 0 < p) (view : A → Y) (y : Y) :
    mass (fun o => (f o).map view) (some y) / p = mass view y := by
  rw [map_success law,mul_div_cancel_left₀ _ (ne_of_gt positive)]

include law in
theorem abort [Nonempty Ω] [Nonempty A] : mass f none = 1-p := by
  have all := total_mass f
  rw [Fintype.sum_option] at all
  have t : (∑ a, mass f (some a)) = p := by
    simp only [law _,Finset.sum_const,Finset.card_univ,nsmul_eq_mul]
    rw [mul_left_comm, mul_one_div, div_self (ne_of_gt (weight_pos A)),mul_one]
  rw [t] at all
  exact eq_sub_iff_add_eq.mpr all

/-- The probability discrepancy after any deterministic observation.
    An event on an arbitrary output space can be composed with view. -/
def TVLe (f : Ω → Y) (g : Ψ → Y) (r : ℚ) : Prop :=
  ∀ test : Y → Bool,
    |mass (fun o => test (f o)) true - mass (fun j => test (g j)) true| ≤ r

def TVEq (f : Ω → Y) (g : Ψ → Y) (r : ℚ) : Prop :=
  TVLe f g r ∧ ∃ test : Y → Bool,
    |mass (fun o => test (f o)) true - mass (fun j => test (g j)) true| = r

omit [Fintype A] in
theorem process {s : Ω → A} {t : Ψ → A} (distance : TVLe s t p) (view : A → Y) :
    TVLe (fun o => view (s o)) (fun j => view (t j)) p :=
  fun test => distance (fun a => test (view a))

theorem test_mass [Nonempty Ω] (g : Ω → Bool) : mass g true + mass g false = 1 := by
  have t := total_mass g
  rw [Fintype.sum_bool] at t
  exact t

include law in
theorem gated (view : Option A → Bool) (x : Bool) (miss : view none ≠ x) :
    mass (fun o => view (f o)) x = p * mass (fun a => view (some a)) x := by
  rw [← map_success law]
  apply same_event
  intro o
  cases f o <;> simp [miss]

include law in
theorem variation [Nonempty Ω] [Nonempty A] : TVEq f some (1-p) := by
  have nonneg : 0 ≤ 1-p := by rw [← abort law]; exact (mass_range f none).1
  constructor
  · intro test
    let obs := fun a => test (some a)
    have h (x : Bool) : |p * mass obs x - mass obs x| ≤ 1-p := by
      rw [show p * mass obs x - mass obs x = -(1-p)*mass obs x by ring,
        abs_mul,abs_neg,abs_of_nonneg nonneg,abs_of_nonneg (mass_range obs x).1]
      exact mul_le_of_le_one_right nonneg (mass_range obs x).2
    cases t : test none with
    | false =>
      rw [gated law test true (by simp [t])]
      exact h true
    | true =>
      have real := test_mass (fun o => test (f o))
      rw [gated law test false (by simp [t])] at real
      have ideal := test_mass obs
      rw [show mass (fun o => test (f o)) true - mass obs true =
          -(p * mass obs false - mass obs false) by
            change mass (fun o => test (f o)) true + p*mass obs false = 1 at real
            linarith,abs_neg]
      exact h false
  · refine ⟨Option.isNone,?_⟩
    have no : mass (fun a : A => Option.isNone (some a)) true = 0 :=
      mass_zero _ _ (fun _ => by simp)
    have yes : mass (fun o => Option.isNone (f o)) true = mass f none := by
      apply same_event
      intro o
      cases f o <;> simp
    rw [yes,no,sub_zero,abort law,abs_of_nonneg nonneg]

theorem split_bad (g h bad : Ω → Bool) (agree : ∀ o, bad o = false → g o = h o) :
    mass g true ≤ mass h true + mass bad true := by
  let k : Fiber g true → Fiber h true ⊕ Fiber bad true := fun u =>
    if hit : bad u.val = true then .inr ⟨u.val,hit⟩
    else .inl ⟨u.val,(agree u.val (Bool.eq_false_iff.mpr hit)).symm.trans u.property⟩
  let forget : Fiber h true ⊕ Fiber bad true → Ω := Sum.elim Subtype.val Subtype.val
  have inv (u : Fiber g true) : forget (k u) = u.val := by
    unfold k
    split <;> rfl
  have inj : Function.Injective k := fun u v eq =>
    Subtype.ext ((inv u).symm.trans ((congrArg forget eq).trans (inv v)))
  have count := count_bound _ _ k inj
  rw [card_sum,card_eq,card_eq] at count
  rw [mass,mass,mass,← add_div,← Nat.cast_add]
  exact div_le_div_of_nonneg_right (Nat.cast_le.mpr count) (Nat.cast_nonneg _)

/-- Additional implementation or arithmetic failures need a separate
    bound. Agreement outside the event is an explicit hypothesis. -/
theorem coupled (s t : Ω → Y) (bad : Ω → Bool)
    (agree : ∀ o, bad o = false → s o = t o) : TVLe s t (mass bad true) := by
  intro test
  have a := split_bad (fun o => test (s o)) (fun o => test (t o)) bad
    (fun o h => congrArg test (agree o h))
  have b := split_bad (fun o => test (t o)) (fun o => test (s o)) bad
    (fun o h => congrArg test (agree o h).symm)
  rw [abs_le]
  constructor <;> linarith

theorem triangle {Δ : Type} [Fintype Δ] {s : Ω → Y} {t : Ψ → Y} {u : Δ → Y}
    {r r' : ℚ} (first : TVLe s t r) (second : TVLe t u r') : TVLe s u (r+r') := by
  intro test
  exact (abs_sub_le _ (mass (fun j => test (t j)) true) _).trans
    (add_le_add (first test) (second test))

#print axioms split_bad
#print axioms coupled
#print axioms triangle
#print axioms same_event
#print axioms card_eq
#print axioms map_mass
#print axioms map_success
#print axioms conditional
#print axioms abort
#print axioms process
#print axioms test_mass
#print axioms gated
#print axioms variation
end
end Chord.Conditioning
