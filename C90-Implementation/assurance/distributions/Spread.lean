import Uniformity

/-! Point probabilities for Chord. LowDistinct is an explicit assumption
    about the instantiation of the action on the signed nibble tapes. -/
namespace Chord.Spread
open Fintype Chord.Counting Chord.Tapes Chord.Randomized Chord.Concrete ChordWire
open scoped Classical
noncomputable section

variable {h n s w γ : ℕ} {Γ : Type} [AddCommGroup Γ]
variable (X : Action h Γ) (act : Tape n → Γ)

def LowDistinct : Prop :=
  ∀ hi : Upper n, Function.Injective (fun lo : Lower n => X.A (act (combine hi lo)))

def pub (t : Tape n) : Digit h := public X (act t)
def eligible (t : Tape n) : Bool := decide (pub X act t ≠ 0)

/-- Only used to count fibers. The sign of zero need not be unique. -/
def side (x : R h) := decide (lift (fold x) = x)

theorem side_injective {x y : R h} (e : fold x = fold y) (same : side x = side y) : x = y := by
  have b : lift (fold x) = x ↔ lift (fold y) = y := by
    have z := congrArg (fun t => t = true) same
    simpa [side] using Iff.of_eq z
  by_cases a : lift (fold x) = x
  · exact a.symm.trans ((congrArg lift e).trans (b.mp a))
  · have l := (lift_fold x).resolve_left a
    have r := (lift_fold y).resolve_left (mt b.mpr a)
    exact neg_injective (l.symm.trans ((congrArg lift e).trans r))

theorem fold_zero_iff (x : R h) : fold x = 0 ↔ x = 0 := by
  have e : fold (0 : R h) = 0 := by simp [fold]
  rw [← e,T1,neg_zero,or_self]

def label (t : Tape n) := (upper t,side (X.A (act t)))

variable (distinct : LowDistinct X act)

include distinct in
theorem oriented_unique {t u : Tape n} (hi : upper t = upper u)
    (oriented : X.A (act t) = X.A (act u)) : t = u := by
  have l : lower t = lower u := by
    apply distinct (upper t)
    change X.A (act (combine (upper t) (lower t))) = X.A (act (combine (upper t) (lower u)))
    rw [upper_lower,hi,upper_lower]
    exact oriented
  exact (splitTape n).injective (Prod.ext hi l)

include distinct in
theorem labeled_unique {t u : Tape n} (same : pub X act t = pub X act u)
    (tag : label X act t = label X act u) : t = u :=
  oriented_unique X act distinct (congrArg Prod.fst tag)
    (side_injective same (congrArg Prod.snd tag))

include distinct in
theorem public_count (v : Digit h) : points (pub X act) v ≤ 8^n * 2 := by
  have bound : points (pub X act) v ≤ card (Upper n × Bool) := by
    apply count_bound _ _ (fun t => label X act t.val)
    intro t u e
    exact Subtype.ext (labeled_unique X act distinct (t.2.trans u.2.symm) e)
  rw [card_prod,upper_card,card_bool] at bound
  exact bound

include distinct in
theorem zero_count : points (pub X act) 0 ≤ 8^n := by
  rw [← upper_card]
  apply count_bound _ _ (fun t => upper t.val)
  intro t u e
  apply Subtype.ext
  exact oriented_unique X act distinct e
    (((fold_zero_iff _).mp t.2).trans ((fold_zero_iff _).mp u.2).symm)

theorem failure_eq_zero :
    card (Rejection.No (eligible X act)) = points (pub X act) 0 := by
  have e : Fiber (pub X act) 0 ≃ Rejection.No (eligible X act) :=
    Equiv.subtypeEquivRight (fun t => by simp [eligible])
  exact (count_via _ _ e).symm

theorem tape_factor (n : ℕ) : 8^n * 2^n = (16:ℕ)^n := by
  rw [← Nat.mul_pow]

include distinct in
theorem zero_mass : mass (pub X act) 0 ≤ 1 / (2^n : ℚ) := by
  have b : points (pub X act) 0 * 2^n ≤ 1 * card (Tape n) := by
    rw [one_mul,tape_card,← tape_factor]
    exact Nat.mul_le_mul_right _ (zero_count X act distinct)
  have z := mass_le_ratio _ _ (Nat.pow_pos (by decide : 0 < 2)) b
  simpa only [Nat.cast_one,Nat.cast_pow,Nat.cast_ofNat] using z

include distinct in
theorem public_mass (v : Digit h) : mass (pub X act) v ≤ 2 / (2^n : ℚ) := by
  have b : points (pub X act) v * 2^n ≤ 2 * card (Tape n) := by
    rw [tape_card,← tape_factor,← Nat.mul_assoc,Nat.mul_comm 2 (8^n)]
    exact Nat.mul_le_mul_right _ (public_count X act distinct v)
  have z := mass_le_ratio _ _ (Nat.pow_pos (by decide : 0 < 2)) b
  simpa only [Nat.cast_pow,Nat.cast_ofNat] using z

/- The salt and the folded sender are both part of the serialized
    packet. Byte equality constrains both even for an arbitrary public u. -/
include distinct in
theorem ciphertext_count (u : Digit h) (m : Msg h) (ct : Bytes)
    (cap : limit h (2^s) ≤ 256^w) :
    points (randomBytes X act w u m : Coin n s → Bytes) ct ≤ 8^n * 2 := by
  have b : points (randomBytes X act w u m : Coin n s → Bytes) ct ≤ card (Upper n × Bool) := by
    apply count_bound _ _ (fun t => label X act t.val.1)
    intro t v eq
    have z := encoded_injective _ _ cap (t.2.trans v.2.symm)
    apply Subtype.ext
    apply Prod.ext
    · exact labeled_unique X act distinct (congrArg (fun p => p.2.1) z) eq
    · exact congrArg Prod.fst z
  rw [card_prod,upper_card,card_bool] at b
  exact b

theorem budget_factor (bits : n+s = γ+1) : 8^n * 2 * 2^γ = card (Coin n s) := by
  rw [coin_card,← tape_factor,Nat.mul_assoc (8^n),Nat.mul_comm 2 (2^γ),
    ← Nat.pow_succ,← show n+s=γ.succ from bits,Nat.pow_add,Nat.mul_assoc]

/- Every individual ciphertext, including those outside the image,
    has probability at most 2^(-γ) under independent uniform coins. -/
include distinct in
theorem spread (u : Digit h) (m : Msg h) (ct : Bytes)
    (cap : limit h (2^s) ≤ 256^w) (bits : n+s = γ+1) :
    mass (randomBytes X act w u m : Coin n s → Bytes) ct ≤ 1 / (2^γ : ℚ) := by
  have b : points (randomBytes X act w u m : Coin n s → Bytes) ct * 2^γ ≤ 1 * card (Coin n s) := by
    rw [one_mul,← budget_factor bits]
    exact Nat.mul_le_mul_right _ (ciphertext_count X act distinct u m ct cap)
  have z := mass_le_ratio _ _ (Nat.pow_pos (by decide : 0 < 2)) b
  simpa only [Nat.cast_one,Nat.cast_pow,Nat.cast_ofNat] using z

theorem retry_exact (trials : ℕ) :
    mass (Rejection.pick (eligible X act) trials) none = (mass (pub X act) 0)^trials := by
  rw [Rejection.failure,failure_eq_zero,mass]

include distinct in
theorem retry_bound (trials : ℕ) :
    mass (Rejection.pick (eligible X act) trials) none ≤ (1 / (2^n : ℚ))^trials := by
  rw [retry_exact]
  exact pow_le_pow_left₀ (mass_range _ _).1 (zero_mass X act distinct) _

include distinct in
theorem eligible_exists (hn : 0 < n) : ∃ t, eligible X act t = true := by
  by_contra miss
  have z : ∀ t, eligible X act t = false := fun t =>
    Bool.eq_false_iff.mpr (fun f => miss ⟨t,f⟩)
  let e : Tape n ≃ Rejection.No (eligible X act) := {
    toFun := fun t => ⟨t,z t⟩
    invFun := Subtype.val
    left_inv := fun _ => rfl
    right_inv := fun _ => rfl }
  have le : card (Tape n) ≤ 8^n := by
    rw [card_congr e,failure_eq_zero]
    exact zero_count X act distinct
  rw [tape_card] at le
  exact (Nat.not_lt_of_ge le) (Nat.pow_lt_pow_left (by decide) (Nat.ne_of_gt hn))

include distinct in
theorem keygen_live (hn : 0 < n) :
    mass (Rejection.pick (eligible X act) 2) none < 1 := by
  obtain ⟨_,ok⟩ := eligible_exists X act distinct hn
  exact Rejection.failure_strict _ _ ok (by decide)

theorem keygen_conditional (t : Tape n) (ok : pub X act t ≠ 0) :
    let draw := Rejection.pick (eligible X act) 2
    mass draw (some t) / (1 - mass draw none) =
      1 / (card (Rejection.Yes (eligible X act)) : ℚ) :=
  Rejection.conditioned _ _ (show eligible X act t = true from decide_eq_true ok) (by decide)

#print axioms side_injective
#print axioms fold_zero_iff
#print axioms oriented_unique
#print axioms labeled_unique
#print axioms public_count
#print axioms zero_count
#print axioms failure_eq_zero
#print axioms tape_factor
#print axioms zero_mass
#print axioms public_mass
#print axioms ciphertext_count
#print axioms budget_factor
#print axioms spread
#print axioms retry_exact
#print axioms retry_bound
#print axioms eligible_exists
#print axioms keygen_live
#print axioms keygen_conditional
end
end Chord.Spread
