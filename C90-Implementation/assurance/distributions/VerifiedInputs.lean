import Parameters
import FOPremises
import Mathlib.Data.Real.Basic
import Mathlib.Data.Rat.Cast.Order
import Mathlib.Data.Rat.Cast.Lemmas

/-! The finite, scheme-specific inputs used by the numerical
    instantiation. These are individual facts about the model. -/
namespace Chord.Verified
open Chord.Counting Chord.Tapes Chord.Randomized Chord.FO Chord.Concrete ChordWire
open Chord.DistributionProfile
open scoped Classical
noncomputable section

variable (d : Params) {Γ : Type} [AddCommGroup Γ]
variable (X : Action d.h Γ) (act : Tape d.n → Γ) (valid : Digit d.h → Bool)

/-- Every value of the recipient, every fixed plaintext, every
    serialized output, and independent uniform encryption coins. -/
def PointBound (σ : ℝ) : Prop :=
  ∀ (u : Digit d.h) (m : Msg d.h) (ct : Bytes),
    ((mass (randomBytes X act d.cw u m : Coin d.n d.s → Bytes) ct : ℚ) : ℝ) ≤ σ

/-- A finite selector may correlate all choices of message and G.
    In addition to this event bound, Inputs records the pointwise law. -/
def FailBound (δ : ℝ) : Prop :=
  ∀ (a : Γ) (Ω : Type) [Fintype Ω] (g : Ω → GTable d.h d.n d.s) (m : Ω → Msg d.h),
    ((mass (fun o => decide (decrypt X (codec d.h (2^d.s) d.cw valid) a
      (enc X act valid a d.cw (g o) (m o)) ≠ some (m o))) true : ℚ) : ℝ) ≤ δ

/-- Summary of concrete FO inputs. Decapsulation equations are for
    every H and G, not just tables in an average experiment. -/
structure Inputs : Prop where
  dimensions : Valid d
  messageSpace : Fintype.card (Msg d.h) = (d.h+1)^2
  coinSpace : Fintype.card (Coin d.n d.s) = 2^(4*d.n+d.s)
  keySpace : Fintype.card Key = 2^256
  recipientSupport : ∃ t, Spread.eligible X act t = true
  keyLive : mass (drawKey d X act) none < 1
  messageLive : mass (drawMessage d) none < 1
  keyLaw : ∀ t, Spread.pub X act t ≠ 0 →
    mass (drawKey d X act) (some t) / (1 - mass (drawKey d X act) none) =
      1 / (Fintype.card (Rejection.Yes (Spread.eligible X act)) : ℚ)
  messageLaw : ∀ m,
    mass (drawMessage d) (some m) / (1 - mass (drawMessage d) none) =
      1 / (Fintype.card (Msg d.h) : ℚ)
  rawCoinLaw : ∀ (Y : Type) (f : GTable d.h d.n d.s → Y) (y : Y),
    mass (fun raw : Msg d.h → GInput d =>
      f (fun m => (slice d.n d.s (2^d.gDiscard) (raw m)).1)) y = mass f y
  framed : ∀ (p q : Fin 65536) (a b : Byte) (u v : Digit d.h) (m m' : Msg d.h),
    input p a d.pw d.mw u m = input q b d.pw d.mw v m' ↔
      p = q ∧ a = b ∧ u = v ∧ m = m'
  honest : ∀ a m (r : Coin d.n d.s),
    decrypt X (codec d.h (2^d.s) d.cw valid) a
      (randomBytes X act d.cw (public X a) m r) = some m
  exact : ∀ a (g : GTable d.h d.n d.s) m,
    decrypt X (codec d.h (2^d.s) d.cw valid) a (enc X act valid a d.cw g m) = some m
  accept : ∀ a (g : GTable d.h d.n d.s) k ct key,
    dec X act valid a d.cw g k ct = some key ↔
      ∃ m, enc X act valid a d.cw g m = ct ∧ k m = key
  reject : ∀ a (g : GTable d.h d.n d.s) k ct,
    dec X act valid a d.cw g k ct = none ↔ ¬∃ m, enc X act valid a d.cw g m = ct

variable (profile : Valid d) (distinct : Spread.LowDistinct X act)
  (complete : ∀ t, valid (public X (act t)) = true)

include profile distinct complete in
theorem inputs : Inputs d X act valid where
  dimensions := profile
  messageSpace := message_card _
  coinSpace := coin_bits _ _
  keySpace := key_space
  recipientSupport := Spread.eligible_exists X act distinct profile.nonempty
  keyLive := (key_retry d X act profile distinct).2.2
  messageLive := (message_retry d profile).2.2
  keyLaw := key_uniform d X act
  messageLaw := message_uniform d profile
  rawCoinLaw := fun _ f y => trimmed_table _ (Nat.pow_pos (by decide)) f y
  framed := fun p q a b u v m m' => input_names p q a b u v m m' profile.pkFits profile.msgFits
  honest := perfect_decryption X act valid complete profile.ctFits
  exact := fun a => always_recovers X act valid a profile.ctFits complete
  accept := fun a => accepted_iff X act valid a profile.ctFits complete
  reject := fun a => rejected_iff X act valid a profile.ctFits complete

include profile distinct in
theorem point : PointBound d X act (1 / (2:ℝ)^(4*d.t)) := by
  intro u m ct
  have t := (Rat.cast_le (K := ℝ)).mpr (DistributionProfile.spread d X act profile distinct u m ct)
  simpa only [Rat.cast_div,Rat.cast_one,Rat.cast_pow,Rat.cast_ofNat] using t

include profile complete in
theorem noFailure : FailBound d X act valid 0 := by
  intro a Ω _ g m
  rw [failure_zero X act valid a profile.ctFits complete g m,Rat.cast_zero]

/-- Every larger spread cap and every nonnegative failure allowance
    are also valid, with explicit order hypotheses. -/
theorem point_weaken {σ σ' : ℝ} (p : PointBound d X act σ) (h : σ ≤ σ') :
    PointBound d X act σ' := fun u m ct => le_trans (p u m ct) h

theorem fail_weaken {δ δ' : ℝ} (p : FailBound d X act valid δ) (h : δ ≤ δ') :
    FailBound d X act valid δ' := fun a Ω _ g m => le_trans (p a Ω g m) h

#print axioms inputs
#print axioms point
#print axioms noFailure
#print axioms point_weaken
#print axioms fail_weaken
end
end Chord.Verified
