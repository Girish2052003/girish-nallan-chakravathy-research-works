import FOPremises

/-! No direct H access, with classical decapsulation outside the
    challenge. The identical view is proved by an involution on a finite
    uniform input space. No quantum execution model is encoded here. -/
namespace Chord.KeyCoupling
open Chord.Counting Chord.Tapes Chord.FO Chord.Concrete ChordWire
open scoped Classical
noncomputable section

variable {I V Ω Y : Type} [DecidableEq I]

def exchange (i : I) (t : (I → V) × V) : (I → V) × V :=
  ((fun j => if j = i then t.2 else t.1 j),t.1 i)

theorem twice (i : I) (t : (I → V) × V) : exchange i (exchange i t) = t := by
  apply Prod.ext
  · funext j
    by_cases h : j = i <;> simp [exchange,h]
  · simp [exchange]

def swapAt (V : Type) (index : Ω → I) : Equiv.Perm (Ω × ((I → V) × V)) where
  toFun := fun p => (p.1,exchange (index p.1) p.2)
  invFun := fun p => (p.1,exchange (index p.1) p.2)
  left_inv := fun p => Prod.ext rfl (twice (index p.1) p.2)
  right_inv := fun p => Prod.ext rfl (twice (index p.1) p.2)

/-- The observer is restricted only by its independence from H at the
    distinguished address when all other inputs are fixed. -/
theorem one_hidden_entry [Fintype I] [Fintype V] [Fintype Ω]
    (index : Ω → I) (obs : Ω → V → (I → V) → Y)
    (hidden : ∀ o k g g', (∀ j, j ≠ index o → g j = g' j) → obs o k g = obs o k g') (y : Y) :
    mass (fun p : Ω × ((I → V) × V) => obs p.1 (p.2.1 (index p.1)) p.2.1) y =
      mass (fun p : Ω × ((I → V) × V) => obs p.1 p.2.2 p.2.1) y := by
  have t := mass_reindex (fun p : Ω × ((I → V) × V) => obs p.1 p.2.2 p.2.1) (swapAt V index) y
  refine Eq.trans ?_ t
  apply mass_congr
  intro p
  apply hidden
  intro j hj
  change p.2.1 j = if j = index p.1 then p.2.2 else p.2.1 j
  rw [if_neg hj]

abbrev Replies (challenge : Bytes) := {ct : Bytes // ct ≠ challenge} → Option Key

variable {h n s w : ℕ} {Γ : Type} [AddCommGroup Γ]
variable (X : Action h Γ) (act : Tape n → Γ) (valid : Digit h → Bool) (a : Γ)
variable (cap : limit h (2^s) ≤ 256^w) (complete : ∀ t, valid (public X (act t)) = true)

def answers (w : ℕ) (g : GTable h n s) (m : Msg h) (k : HTable h) :
    Replies (enc X act valid a w g m) :=
  fun ct => dec X act valid a w g k ct.1

include cap complete in
theorem unchanged (g : GTable h n s) (m : Msg h) (k k' : HTable h)
    (same : ∀ j, j ≠ m → k j = k' j) :
    answers X act valid a w g m k = answers X act valid a w g m k' := by
  funext ct
  unfold answers
  cases e : dec X act valid a w g k ct.val with
  | none =>
    have r := (rejected_iff X act valid a cap complete g k ct.val).mp e
    exact ((rejected_iff X act valid a cap complete g k' ct.val).mpr r).symm
  | some value =>
    obtain ⟨j,hj,hk⟩ := (accepted_iff X act valid a cap complete g k ct.val value).mp e
    have ne : j ≠ m := by
      intro eq
      apply ct.property
      rw [← hj,eq]
    exact ((accepted_iff X act valid a cap complete g k' ct.val value).mpr
      ⟨j,hj,(same j ne).symm.trans hk⟩).symm

/- Ω can include G, the chosen message and other randomness. The
   observer can use the entire permitted response function. -/
include cap complete in
theorem identical_law [Fintype Ω] (g : Ω → GTable h n s) (m : Ω → Msg h)
    (view : (o : Ω) → Key → Replies (enc X act valid a w (g o) (m o)) → Y) (y : Y) :
    mass (fun p : Ω × (HTable h × Key) =>
      view p.1 (p.2.1 (m p.1)) (answers X act valid a w (g p.1) (m p.1) p.2.1)) y =
    mass (fun p : Ω × (HTable h × Key) =>
      view p.1 p.2.2 (answers X act valid a w (g p.1) (m p.1) p.2.1)) y := by
  apply one_hidden_entry m
    (fun o key table => view o key (answers X act valid a w (g o) (m o) table))
  intro o key k k' same
  rw [unchanged X act valid a cap complete _ _ k k' same]

/-- Absolute guessing bias under the convention true = real. -/
def bias {A : Type} [Fintype A] (real random : A → Bool) : ℚ :=
  |(mass real true + mass random false) / 2 - 1/2|

theorem bias_zero {A : Type} [Fintype A] [Nonempty A] (real random : A → Bool)
    (same : mass real true = mass random true) : bias real random = 0 := by
  have total := total_mass random
  rw [Fintype.sum_bool] at total
  rw [bias,same,total,sub_self,abs_zero]

include cap complete in
theorem no_direct_H [Fintype Ω] [Nonempty Ω] (g : Ω → GTable h n s) (m : Ω → Msg h)
    (view : (o : Ω) → Key → Replies (enc X act valid a w (g o) (m o)) → Bool) :
    bias (fun p : Ω × (HTable h × Key) =>
      view p.1 (p.2.1 (m p.1)) (answers X act valid a w (g p.1) (m p.1) p.2.1))
      (fun p : Ω × (HTable h × Key) =>
      view p.1 p.2.2 (answers X act valid a w (g p.1) (m p.1) p.2.1)) = 0 :=
  bias_zero _ _ (identical_law X act valid a cap complete g m view true)

#print axioms twice
#print axioms one_hidden_entry
#print axioms unchanged
#print axioms identical_law
#print axioms bias_zero
#print axioms no_direct_H
end
end Chord.KeyCoupling
