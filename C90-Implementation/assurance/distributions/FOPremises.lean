import Spread
import IdealTable
import MessageDraw
import Transcript

/-! Positive hypotheses of the explicit-rejection transform, for the
    finite ideal-function model at one fixed profile and recipient. -/
namespace Chord.FO
open Fintype Chord.Counting Chord.Tapes Chord.Randomized Chord.Concrete ChordWire
open scoped Classical
noncomputable section

abbrev Key := Fin (2^256)
abbrev GTable (h n s : ℕ) := Msg h → Coin n s
abbrev HTable (h : ℕ) := Msg h → Key

variable {h n s w pw mw : ℕ} {Γ : Type} [AddCommGroup Γ]

theorem key_space : card Key = 2^256 := Fintype.card_fin _

def input (profile : Fin 65536) (tag : Byte) (pw mw : ℕ) (u : Digit h) (m : Msg h) :=
  Transcript.frame profile tag pw mw u.val (MessageDraw.number m)

theorem input_names (p q : Fin 65536) (a b : Byte) (u v : Digit h) (m m' : Msg h)
    (pkFits : h+1 ≤ 256^pw) (msgFits : MessageDraw.size h ≤ 256^mw) :
    input p a pw mw u m = input q b pw mw v m' ↔ p = q ∧ a = b ∧ u = v ∧ m = m' := by
  rw [input,input,Transcript.names _ _ _ _ _ _ _ _ _ _
    (Nat.lt_of_lt_of_le (ZMod.val_lt u) pkFits) (Nat.lt_of_lt_of_le (ZMod.val_lt v) pkFits)
    (Nat.lt_of_lt_of_le (MessageDraw.number_bound m) msgFits)
    (Nat.lt_of_lt_of_le (MessageDraw.number_bound m') msgFits)]
  rw [(ZMod.val_injective (h+1)).eq_iff,MessageDraw.number_injective.eq_iff]

theorem distinct_purposes (p : Fin 65536) (u v : Digit h) (m m' : Msg h) :
    input p 71 pw mw u m ≠ input p 72 pw mw v m' := Transcript.separated _ _ _ _ _ _ _ _

theorem hash_slices (x y : Msg h) (c : Coin n s) (k : Key) :
    mass (fun t : GTable h n s × HTable h => (t.1 x,t.2 y)) (c,k) =
      1 / (2^(4*n+s) : ℚ) * (1 / (2^256 : ℚ)) := by
  rw [IdealTable.two_tables,coin_bits,key_space,Nat.cast_pow,Nat.cast_pow,Nat.cast_ofNat]

def slice (n s k : ℕ) : Fin (k*(16^n*2^s)) ≃ Coin n s × Fin k :=
  trim (coinEquiv n s) k (Nat.mul_pos (Nat.pow_pos (by decide)) (Nat.pow_pos (by decide)))

/-- Discarding unused high bits of each G output preserves the full
    law of the function, including repeated and correlated lookups. -/
theorem trimmed_table {Y : Type} (k : ℕ) (pos : 0 < k) (f : GTable h n s → Y) (y : Y) :
    mass (fun raw : Msg h → Fin (k*(16^n*2^s)) =>
      f (fun m => (slice n s k (raw m)).1)) y = mass f y := by
  letI : NeZero k := ⟨Nat.ne_of_gt pos⟩
  exact IdealTable.trim_table (slice n s k) f y

variable (X : Action h Γ) (act : Tape n → Γ)
variable (valid : Digit h → Bool) (a : Γ)

def mapped (g : GTable h n s) := fun m => coins act (g m)

def enc (w : ℕ) (g : GTable h n s) (m : Msg h) :=
  encrypt X (codec h (2^s) w valid) (mapped act g) (public X a) m

def dec (w : ℕ) (g : GTable h n s) (k : HTable h) (ct : Bytes) :=
  decaps X (codec h (2^s) w valid) (mapped act g) k a ct

theorem fixed_coin_law (w : ℕ) (m : Msg h) (ct : Bytes) :
    mass (fun g : GTable h n s => enc X act valid a w g m) ct =
      mass (randomBytes X act w (public X a) m : Coin n s → Bytes) ct :=
  by
    have e : (fun g : GTable h n s => enc X act valid a w g m) =
        (fun g : GTable h n s => randomBytes X act w (public X a) m (g m)) := by
      funext g
      rfl
    rw [e]
    exact IdealTable.fixed_law m (randomBytes X act w (public X a) m : Coin n s → Bytes) ct

theorem independent_key (w : ℕ) (m : Msg h) (ct : Bytes) (k : Key) :
    mass (fun t : GTable h n s × HTable h => (enc X act valid a w t.1 m,t.2 m)) (ct,k) =
    mass (randomBytes X act w (public X a) m : Coin n s → Bytes) ct * (1 / (2^256 : ℚ)) := by
  have t := mass_product (fun g : GTable h n s => enc X act valid a w g m)
    (fun z : HTable h => z m) ct k
  rw [fixed_coin_law,IdealTable.fixed_uniform,key_space,Nat.cast_pow,Nat.cast_ofNat] at t
  exact t

variable (cap : limit h (2^s) ≤ 256^w) (complete : ∀ t, valid (public X (act t)) = true)

include cap in
theorem spread_fixed {γ : ℕ} (distinct : Spread.LowDistinct X act)
    (bits : n+s = γ+1) (m : Msg h) (ct : Bytes) :
    mass (fun g : GTable h n s => enc X act valid a w g m) ct ≤ 1 / (2^γ : ℚ) := by
  rw [fixed_coin_law]
  exact Spread.spread X act distinct _ _ _ cap bits

include cap complete in
theorem parses (g : GTable h n s) : honest X (codec h (2^s) w valid) (mapped act g) a :=
  fun m => decoded valid _ (complete (g m).1) cap

include cap complete in
theorem always_recovers (g : GTable h n s) (m : Msg h) :
    decrypt X (codec h (2^s) w valid) a (enc X act valid a w g m) = some m :=
  T6 X _ _ a (parses X act valid a cap complete g) m

include cap complete in
theorem always_agrees (g : GTable h n s) (k : HTable h) (m : Msg h) :
    dec X act valid a w g k (enc X act valid a w g m) = some (k m) :=
  T7 X _ _ k a (parses X act valid a cap complete g) m

include cap complete in
theorem accepted_iff (g : GTable h n s) (k : HTable h) (ct : Bytes) (key : Key) :
    dec X act valid a w g k ct = some key ↔
    ∃ m, enc X act valid a w g m = ct ∧ k m = key :=
  T8 X _ _ k a (parses X act valid a cap complete g) ct key

include cap complete in
theorem rejected_iff (g : GTable h n s) (k : HTable h) (ct : Bytes) :
    dec X act valid a w g k ct = none ↔ ¬∃ m, enc X act valid a w g m = ct :=
  reject_iff X _ _ k a (parses X act valid a cap complete g) ct

include cap complete in
theorem injective_enc (g : GTable h n s) : Function.Injective (enc X act valid a w g) :=
  injection X _ _ a (parses X act valid a cap complete g)

/- The selector may correlate all of its choices arbitrarily,
   including the message and the function table. -/
include cap complete in
theorem failure_zero {Ω : Type} [Fintype Ω] (g : Ω → GTable h n s) (m : Ω → Msg h) :
    mass (fun o => decide (decrypt X (codec h (2^s) w valid) a
      (enc X act valid a w (g o) (m o)) ≠ some (m o))) true = 0 := by
  apply mass_zero
  intro o
  simp [always_recovers X act valid a cap complete]

#print axioms key_space
#print axioms input_names
#print axioms distinct_purposes
#print axioms hash_slices
#print axioms trimmed_table
#print axioms fixed_coin_law
#print axioms independent_key
#print axioms spread_fixed
#print axioms parses
#print axioms always_recovers
#print axioms always_agrees
#print axioms accepted_iff
#print axioms rejected_iff
#print axioms injective_enc
#print axioms failure_zero
end
end Chord.FO
