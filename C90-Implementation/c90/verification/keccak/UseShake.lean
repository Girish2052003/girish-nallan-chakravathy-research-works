import Sponge
import API

/- Instantiate the deterministic XOF of the existing Chord byte model.
   This theorem concerns functional agreement for honest, total actions. -/
namespace Chord.C90.Keccak
open Chord ChordWire Chord.Concrete Chord.Transcript Chord.API

def output (bytes : List Octet) : Bytes := bytes.map (fun v => v.toFin)

theorem output_width (bs : Bytes) (w : Nat) :
    (output (shakeC (input bs) w)).length = w := by simp [output,shake_length]

def shakeXof : XOF := fun w bs =>
  ⟨decode (output (shakeC (input bs) w)), by
    have h := decode_bound (output (shakeC (input bs) w))
    rwa [output_width] at h⟩

theorem digest_bytes (bs : Bytes) (w : Nat) :
    encode w (shakeXof w bs).val = output (shake64 (input bs) w) := by
  have h := encode_decode (output (shakeC (input bs) w))
  rw [output_width] at h
  exact h.trans (congrArg output (all_messages (input bs) w))

theorem shared_bytes (P : Profile) (u : Digit P.h) (m : Msg P.h) :
    derive P shakeXof u m =
      output (shake64 (input (frame P.label 72 P.pw P.mw u.val (packM P m))) 32) :=
  digest_bytes _ _

variable (P : Profile) {Γ : Type} (X : Action P.h Γ)
  (toAction : (Fin P.n → Int) → Γ) (valid : Digit P.h → Bool)
  (complete : ∀ b, valid (public X b) = true) (t : Fin (16^P.n))
  (good : generated P X toAction t)

include complete good in
theorem shake_agreement (m : Msg P.h) :
    ∃ ct k, ct.length = P.cw ∧ k.length = 32 ∧
      encaps P X toAction valid shakeXof (keyPair P X toAction t).1
        (encode P.mw (packM P m)) = some (ct,k) ∧
      decapsBytes P X toAction valid shakeXof (keyPair P X toAction t).2 ct = some k :=
  agreement P X toAction valid shakeXof complete t good m

include complete good in
theorem shake_acceptance (ct k : Bytes) :
    decapsBytes P X toAction valid shakeXof (keyPair P X toAction t).2 ct = some k ↔
      ∃ msg, encaps P X toAction valid shakeXof (keyPair P X toAction t).1 msg = some (ct,k) :=
  accepted_exact P X toAction valid shakeXof complete t good ct k

#print axioms output_width
#print axioms digest_bytes
#print axioms shared_bytes
#print axioms shake_agreement
#print axioms shake_acceptance
end Chord.C90.Keccak
