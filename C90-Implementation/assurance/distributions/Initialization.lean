import KeyCoupling
import Experiment

/-! Marginals of the two presentations of the single-recipient ideal H
    table. This is a finite probability counterpart of Sample.start in
    the adjacent EasyCrypt project. No cross-language import is assumed. -/
namespace Chord.Initialization
open Chord.Counting Chord.KeyCoupling Chord.Tapes Chord.FO
open scoped Classical
noncomputable section

variable {I V Ω Y : Type} [DecidableEq I]

/-- Side information (recipient, G and challenge message), H,
    displayed key and fresh key, in that order. -/
abbrev Start (Ω I V : Type) := (Ω × ((I → V) × V)) × V

/-- The extra unused H entry and key are hidden from the observation.
    The effective H table, displayed key and side information are visible. -/
def start (index : Ω → I) (b : Bool) (view : Ω → (I → V) → V → Y)
    (p : Start Ω I V) : Y :=
  let special := if b then p.1.2.2 else p.2
  view p.1.1 (fun j => if j = index p.1.1 then special else p.1.2.1 j) p.1.2.2

def ordinary (index : Ω → I) (b : Bool) (view : Ω → (I → V) → V → Y)
    (p : Ω × ((I → V) × V)) : Y :=
  view p.1 p.2.1 (if b then p.2.1 (index p.1) else p.2.2)

/-- Exchange displayed and fresh slots only for the independent case.
    The first slot will later be exchanged with the table entry. -/
def reorder (Ω I V : Type) (b : Bool) : Equiv.Perm (Start Ω I V) where
  toFun := fun p => if b then p else ((p.1.1,(p.1.2.1,p.2)),p.1.2.2)
  invFun := fun p => if b then p else ((p.1.1,(p.1.2.1,p.2)),p.1.2.2)
  left_inv := by intro p; cases b <;> rfl
  right_inv := by intro p; cases b <;> rfl

variable (index : Ω → I) (b : Bool) (view : Ω → (I → V) → V → Y)

def change (V : Type) (index : Ω → I) (b : Bool) : Equiv.Perm (Start Ω I V) :=
  ((reorder Ω I V b).trans (Equiv.prodCongr (swapAt V index) (Equiv.refl V))).trans
    (reorder Ω I V b)

theorem pointwise (p : Start Ω I V) :
    start index b view p = ordinary index b view (change V index b p).1 := by
  cases b
  · rfl
  · simp [start,ordinary,change,reorder,swapAt,exchange]

variable [Fintype I] [Fintype V] [Fintype Ω] [Nonempty V]

/-- For either bit and every deterministic observation, the replacement
    program has the same output law as the ordinary ideal experiment. -/
theorem same_law (y : Y) :
    mass (start index b view) y = mass (ordinary index b view) y := by
  have t := mass_reindex (fun p : Start Ω I V => ordinary index b view p.1)
    (change V index b) y
  exact (mass_congr _ _ (pointwise index b view) y).trans
    (t.trans (mass_project (ordinary index b view) y))

abbrev Side (Secret : Type) (h n s : ℕ) := (Secret × GTable h n s) × Msg h

theorem chord_start {Secret : Type} [Fintype Secret] {h n s : ℕ}
    (observe : Side Secret h n s → HTable h → Key → Y) (y : Y) :
    mass (start Prod.snd b observe) y = mass (ordinary Prod.snd b observe) y :=
  same_law Prod.snd b observe y

open Chord.RawBytes Chord.DistributionProfile Chord.Experiment Chord.Conditioning
variable (d : Params) (v : Valid d) (mask : Masked d)
variable {Γ : Type} [AddCommGroup Γ] (X : Action d.h Γ) (act : Tape d.n → Γ)
variable (distinct : Spread.LowDistinct X act)

abbrev ChordSide := Side (Secret d X act) d.h d.n d.s

def align :
    (Sample d X act × Key) ≃ ChordSide d X act × (HTable d.h × Key) where
  toFun := fun p => (((p.1.1,p.1.2.2.1),p.1.2.1),(p.1.2.2.2,p.2))
  invFun := fun p => ((p.1.1.1,p.1.2,(p.1.1.2,p.2.1)),p.2.2)
  left_inv := fun _ => rfl
  right_inv := fun _ => rfl

def extra : Block 32 → Option Key :=
  fun o => some (raw (by decide +kernel : 2^256 = 256^32) o)

theorem extra_law : UniformPart extra 1 := by
  intro k
  rw [one_mul]
  let e : Block 32 ≃ Key := raw (by decide +kernel)
  have t := mass_reindex (id : Key → Key) e k
  rw [mass_bijective _ Function.bijective_id] at t
  exact Eq.trans (same_event _ _ _ _ (fun _ => ⟨Option.some.inj,congrArg some⟩)) t

def trial (v : Valid d) (mask : Masked d) := join (bounded d X act v mask) extra

include distinct in
theorem trial_law : UniformPart (trial d X act v mask) (success d X act) := by
  have t := independent (joint d v mask X act distinct) extra_law
  rw [mul_one] at t
  exact t

variable (observe : ChordSide d X act → HTable d.h → Key → Y)

def idealView (p : Sample d X act × Key) := ordinary Prod.snd b observe (align d X act p)

theorem aligned (y : Y) :
    mass (idealView b d X act observe) y = mass (start Prod.snd b observe) y :=
  (mass_reindex _ (align d X act) y).trans (chord_start b observe y).symm

include distinct in
/-- Uniform key and message byte batches, tagged streams for the
    selected recipient and independent challenge bytes. Conditional
    on a successful bounded draw the observed law equals Sample.start
    for the uniform product interpretation of all its draws. -/
theorem conditional_start (y : Y) :
    mass (fun o => (trial d X act v mask o).map (idealView b d X act observe)) (some y) /
      success d X act = mass (start Prod.snd b observe) y :=
  (conditional (trial_law d v mask X act distinct) (live d v X act distinct) _ y).trans
    (aligned b d X act observe y)

theorem input_exists : Nonempty (Raw d × Block 32) := by
  obtain ⟨o⟩ := raw_exists d
  exact ⟨(o,⟨List.replicate 32 0,List.length_replicate⟩)⟩

include v distinct in
theorem start_exists : Nonempty (Start (ChordSide d X act) (Msg d.h) Key) := by
  obtain ⟨s⟩ := sample_exists d v X act distinct
  exact ⟨(align d X act (s,0),0)⟩

include distinct in
theorem test_distance (test : Option Y → Bool) :
    |mass (fun o => test ((trial d X act v mask o).map (idealView b d X act observe))) true -
      mass (fun p => test (some (start Prod.snd b observe p))) true| ≤ 1 - success d X act := by
  have : Nonempty (Raw d × Block 32) := input_exists d
  have : Nonempty (Sample d X act) := sample_exists d v X act distinct
  have eq := aligned b d X act (fun s g k => test (some (observe s g k))) true
  have dist := (variation (trial_law d v mask X act distinct)).1
    (fun o => test (o.map (idealView b d X act observe)))
  change mass (fun p => test (some (idealView b d X act observe p))) true =
    mass (fun p => test (some (start Prod.snd b observe p))) true at eq
  rw [← eq]
  exact dist

variable (decision : ChordSide d X act → HTable d.h → Key → Bool)

def respond (v : Valid d) (mask : Masked d)
    (decision : ChordSide d X act → HTable d.h → Key → Bool)
    (fallback : Bool) (o : Raw d × Block 32) : Bool :=
  ((trial d X act v mask o).map (idealView b d X act decision)).getD fallback

include distinct in
theorem response_mass (fallback : Bool) :
    mass (respond b d X act v mask decision fallback) true =
      success d X act * mass (start Prod.snd b decision) true +
        (if fallback then 1-success d X act else 0) := by
  have : Nonempty (Raw d × Block 32) := input_exists d
  have : Nonempty (Sample d X act) := sample_exists d v X act distinct
  have := start_exists d v X act distinct
  let view := idealView b d X act decision
  have t (k : Bool) (miss : fallback ≠ k) :
      mass (respond b d X act v mask decision fallback) k =
        success d X act * mass (start Prod.snd b decision) k := by
    have q := gated (trial_law d v mask X act distinct) (fun u => (u.map view).getD fallback) k miss
    rw [← aligned b d X act decision k]
    exact q
  cases fallback with
  | false => simpa only [Bool.false_eq_true,if_false,add_zero] using t true (by decide)
  | true =>
    have t' := t false (by decide)
    have h := test_mass (respond b d X act v mask decision true)
    have u := test_mass (start Prod.snd b decision)
    rw [t'] at h
    simp only [if_true]
    rw [show mass (start Prod.snd b decision) false =
        1 - mass (start Prod.snd b decision) true by linarith] at h
    linarith

include distinct in
/-- Fixed abort behavior shared between the two experiments. Only
    sampler exhaustion is modeled here, with no preceding observation
    visible in the abort case. -/
theorem common_abort (fallback : Bool) :
    bias (respond true d X act v mask decision fallback)
      (respond false d X act v mask decision fallback) =
    success d X act * bias (start Prod.snd true decision) (start Prod.snd false decision) := by
  have : Nonempty (Raw d × Block 32) := input_exists d
  have : Nonempty (Sample d X act) := sample_exists d v X act distinct
  have := start_exists d v X act distinct
  have ht := test_mass (respond false d X act v mask decision fallback)
  have hu := test_mass (start Prod.snd false decision)
  have hf := response_mass false d v mask X act distinct decision fallback
  have hr := response_mass true d v mask X act distinct decision fallback
  rw [bias,bias,← abs_of_nonneg (live d v X act distinct).le,← abs_mul]
  congr 1
  rw [hr,show mass (respond false d X act v mask decision fallback) false =
      1 - mass (respond false d X act v mask decision fallback) true by linarith,
      hf,show mass (start Prod.snd false decision) false =
      1 - mass (start Prod.snd false decision) true by linarith]
  ring

#print axioms start_exists
#print axioms input_exists
#print axioms test_distance
#print axioms response_mass
#print axioms common_abort
#print axioms extra_law
#print axioms trial_law
#print axioms aligned
#print axioms conditional_start
#print axioms pointwise
#print axioms same_law
#print axioms chord_start
end
end Chord.Initialization
