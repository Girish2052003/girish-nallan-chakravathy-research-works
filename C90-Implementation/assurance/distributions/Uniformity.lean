import Tapes

/-! Uniform translation, randomized ciphertext correctness and
    canonical encoding at the message, packet and byte interfaces. -/
namespace Chord.Randomized
open Fintype Chord.Counting Chord.Tapes Chord.Concrete ChordWire
open scoped Classical
noncomputable section

variable {h n s w : ℕ}

theorem message_card (h : ℕ) : card (Msg h) = (h+1)^2 := by
  rw [card_prod,ZMod.card,Nat.pow_two]

theorem uniform_shift (t d : Msg h) :
    mass (fun m => m+t) d = 1 / (((h+1)^2 : ℕ) : ℚ) := by
  rw [mass_bijective _ (T5 t),message_card]

variable {Ω Y Γ : Type}

def shift (offset : Ω → Msg h) : Equiv.Perm (Msg h × Ω) where
  toFun := fun p => (p.1 + offset p.2,p.2)
  invFun := fun p => (p.1 - offset p.2,p.2)
  left_inv := fun _ => Prod.ext (add_sub_cancel_right _ _) rfl
  right_inv := fun _ => Prod.ext (sub_add_cancel _ _) rfl

/-- The mask and side information may be correlated. The independent
    uniform message ensures that the translated body is uniform jointly
    with any specified side-information event. -/
theorem joint_body [Fintype Ω] (offset : Ω → Msg h) (info : Ω → Y) (d : Msg h) (y : Y) :
    mass (fun p : Msg h × Ω => (p.1 + offset p.2,info p.2)) (d,y) =
      (1 / (((h+1)^2 : ℕ) : ℚ)) * mass info y := by
  have t := mass_reindex (fun p : Msg h × Ω => (p.1,info p.2)) (shift offset) (d,y)
  refine t.trans ?_
  have u := mass_product (id : Msg h → Msg h) info d y
  rw [mass_bijective _ Function.bijective_id,message_card] at u
  exact u

theorem conditional_body [Fintype Ω] (offset : Ω → Msg h) (info : Ω → Y)
    (d : Msg h) (y : Y) (possible : 0 < mass info y) :
    mass (fun p : Msg h × Ω => (p.1 + offset p.2,info p.2)) (d,y) / mass info y =
      1 / (((h+1)^2 : ℕ) : ℚ) := by
  rw [joint_body,mul_div_cancel_right₀ _ (ne_of_gt possible)]

variable [AddCommGroup Γ] (X : Action h Γ) (act : Tape n → Γ)

def coins (r : Coin n s) : Γ × Fin (2^s) := (act r.1,r.2)

def randomPacket (u : Digit h) (m : Msg h) (r : Coin n s) :=
  emit X u m (coins act r)

def randomBytes (w : ℕ) (u : Digit h) (m : Msg h) (r : Coin n s) : Bytes :=
  encode w (join (randomPacket X act u m r))

theorem body_header (u : Digit h) (d : Msg h) (header : Fin (2^s) × Digit h) :
    mass (fun p : Msg h × Coin n s =>
      let q := randomPacket X act u p.1 p.2
      (q.2.2,(q.1,q.2.1))) (d,header) =
    (1 / (((h+1)^2 : ℕ) : ℚ)) *
      mass (fun r : Coin n s => (r.2,public X (act r.1))) header :=
  joint_body (fun r : Coin n s => sender X (act r.1) u)
    (fun r : Coin n s => (r.2,public X (act r.1))) d header

/-- Model an arbitrary finite distribution of honestly related actions.
    Side information retains the entire input, including both actions. -/
theorem hidden_inputs [Fintype Ω] (a b : Ω → Γ) (d : Msg h) (o : Ω) :
    mass (fun p : Msg h × Ω => (p.1 + sender X (b p.2) (public X (a p.2)),p.2)) (d,o) =
      (1 / (((h+1)^2 : ℕ) : ℚ)) * (1 / (card Ω : ℚ)) := by
  have z := joint_body (fun v => target X (a v) (b v)) id d o
  rw [mass_bijective _ Function.bijective_id] at z
  simpa only [T4_sender,id_eq] using z

theorem exact_recovery (a : Γ) (m : Msg h) (r : Coin n s) :
    recover X a (randomPacket X act (public X a) m r) = m := T6_raw X a m _

theorem encoded_injective {S : ℕ} (p q : Packet h S) (cap : limit h S ≤ 256^w)
    (same : encode w (join p) = encode w (join q)) : p = q := by
  have e := congrArg decode same
  rw [decode_encode _ _ (Nat.lt_of_lt_of_le (join_bound p) cap),
    decode_encode _ _ (Nat.lt_of_lt_of_le (join_bound q) cap)] at e
  have u := congrArg (Concrete.split h S) e
  rw [split_join,split_join] at u
  exact Option.some.inj u

theorem perfect_decryption (valid : Digit h → Bool)
    (complete : ∀ t, valid (public X (act t)) = true)
    (cap : limit h (2^s) ≤ 256^w) (a : Γ) (m : Msg h) (r : Coin n s) :
    decrypt X (codec h (2^s) w valid) a
      (randomBytes X act w (public X a) m r) = some m := by
  change ((codec h (2^s) w valid).parse ((codec h (2^s) w valid).pack
    (randomPacket X act (public X a) m r))).map (recover X a) = _
  rw [decoded valid _ (complete r.1) cap]
  exact congrArg some (exact_recovery X act a m r)

/-- For fixed honest key, coins may differ. Equal randomized
    ciphertexts still force equal messages. -/
theorem disjoint (a : Γ) (m m' : Msg h) (r r' : Coin n s)
    (cap : limit h (2^s) ≤ 256^w)
    (same : randomBytes X act w (public X a) m r = randomBytes X act w (public X a) m' r') :
    m = m' := by
  have e := congrArg (recover X a) (encoded_injective _ _ cap same)
  rw [exact_recovery,exact_recovery] at e
  exact e

/-- Exact characterization of collisions of honest randomized outputs. -/
theorem same_bytes_iff (a : Γ) (m m' : Msg h) (r r' : Coin n s)
    (cap : limit h (2^s) ≤ 256^w) :
    randomBytes X act w (public X a) m r = randomBytes X act w (public X a) m' r' ↔
    m = m' ∧ r.2 = r'.2 ∧ public X (act r.1) = public X (act r'.1) := by
  constructor
  · intro eq
    have e := encoded_injective _ _ cap eq
    exact ⟨disjoint X act a m m' r r' cap eq,congrArg Prod.fst e,
      congrArg (fun p => p.2.1) e⟩
  · rintro ⟨rfl,salt,peer⟩
    simp only [randomBytes,randomPacket,emit,coins,T4,salt,peer]

#print axioms message_card
#print axioms uniform_shift
#print axioms joint_body
#print axioms conditional_body
#print axioms body_header
#print axioms hidden_inputs
#print axioms exact_recovery
#print axioms encoded_injective
#print axioms perfect_decryption
#print axioms disjoint
#print axioms same_bytes_iff
end
end Chord.Randomized
