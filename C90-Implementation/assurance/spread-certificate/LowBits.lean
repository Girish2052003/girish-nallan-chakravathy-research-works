import IdealLaws
import ListedProducts
import Spread

/-! Functional proof of the low-bit lemma in Round 18, Section 5.
    The interface for ideal classes and principal ideals is explicit.
    The equality-to-class step uses freeness of the oriented action. -/
namespace Chord.LowBits
open Chord.Tapes Chord.Certificates Chord.Listed Chord.IdealModel Chord.Counting

variable {qs : List ℕ} {n h : ℕ} {Γ J : Type} [AddCommGroup Γ] [CommMonoid J]
variable {len : qs.length = n} {L : Laws (modulus qs) Γ J}
variable (D : Directions L (primeAt qs len)) (cert : PrimeList qs)

include cert in
theorem integral_properties {a b : Lower n} (different : a ≠ b) :
    let N := L.norm (D.integral a b)
    Squarefree N ∧ 1 < N ∧ N < modulus qs := by
  have pos := fun i => (prime_at cert len i).pos
  dsimp only
  rw [D.integral_norm pos]
  exact ⟨selected_squarefree cert len _,selected_large cert len (nonempty_iff.mpr different),
    selected_small cert len _⟩

include cert in
theorem nontrivial {a b : Lower n} (different : a ≠ b) :
    L.value (D.integral a b) ≠ 0 := by
  intro trivial
  obtain ⟨sq,large,small⟩ := integral_properties D cert different
  obtain ⟨k,eq⟩ := L.trivial_small trivial small
  have one := Nat.isUnit_iff.mp (sq k (dvd_of_eq eq.symm))
  rw [eq,one,Nat.one_mul] at large
  exact Nat.lt_irrefl _ large

include cert in
theorem class_distinct (u : Upper n) :
    Function.Injective (fun a : Lower n => D.tapeClass (combine u a)) := by
  intro a b same
  by_contra ne
  exact nontrivial D cert ne ((D.integral_class u a b).trans (sub_eq_zero.mpr same))

variable (X : Action h Γ) (free : Function.Injective X.A)

include cert free in
theorem low_distinct : Spread.LowDistinct X D.tapeClass :=
  fun u _ _ same => class_distinct D cert u (free same)

include D cert free in
/-- Transfer to any separately supplied interpreter with proven
    agreement on oriented coefficients. -/
theorem transfer (act : Tape n → Γ)
    (matchesTape : ∀ t, X.A (act t) = X.A (D.tapeClass t)) : Spread.LowDistinct X act := by
  intro u a b same
  apply low_distinct D cert X free u
  exact (matchesTape _).symm.trans (same.trans (matchesTape _))

/-- The probability after fixing the three upper bits at each
    coordinate, before averaging over the independent upper bits. -/
theorem fixed_upper (act : Tape n → Γ) (distinct : Spread.LowDistinct X act)
    (u : Upper n) (y : Digit h) :
    mass (fun a : Lower n => public X (act (combine u a))) y ≤ 2 / (2^n : ℚ) := by
  let f := fun a : Lower n => public X (act (combine u a))
  have count : points f y ≤ Fintype.card Bool := by
    apply count_bound _ _ (fun t => Spread.side (X.A (act (combine u t.val))))
    intro a b eq
    exact Subtype.ext (distinct u (Spread.side_injective (a.property.trans b.property.symm) eq))
  have bound : points f y * 2^n ≤ 2 * Fintype.card (Lower n) := by
    rw [lower_card]
    rw [Fintype.card_bool] at count
    exact Nat.mul_le_mul_right _ count
  have law := mass_le_ratio _ _ (Nat.pow_pos (by decide : 0 < 2)) bound
  simpa only [Nat.cast_pow,Nat.cast_ofNat] using law

#print axioms integral_properties
#print axioms nontrivial
#print axioms class_distinct
#print axioms low_distinct
#print axioms transfer
#print axioms fixed_upper
end Chord.LowBits
