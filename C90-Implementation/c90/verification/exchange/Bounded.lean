import Chord
import Control

/-! Composition of the folded-coordinate theorem with the explicit
    failure and ciphertext-comparison model. -/
namespace Chord.C90.Exchange
open Control
variable {h c salts m : Nat} {Γ : Type}
  (X : Action h Γ) (C : Codec h salts (Bytes c))
  (G : Msg h → Γ × Fin salts) (H : Msg h → Bytes 32) (a : Γ)

def result (msg : Msg h) (done : Bool) : Encryption c :=
  ⟨done,encrypt X C G (public X a) msg,H msg⟩

/-- After length checks, successful key decoding and the nonidentity
    guard. The two Boolean arguments retain possible arithmetic failures. -/
def recv (ct : Bytes c) (recovered reentered : Bool) : Reply (Bytes 32) :=
  match decrypt X C a ct with
  | none => (reject,zero 32)
  | some msg =>
      let redo := result X C G H a msg reentered
      decFinish false (recovered && redo.computed) (cmpBytes ct redo.ct) redo.key

theorem recv_ok (ct : Bytes c) (k : Bytes 32) (r e : Bool) :
    recv X C G H a ct r e = (ok,k) ↔
      r = true ∧ e = true ∧
        ∃ msg, decrypt X C a ct = some msg ∧
          encrypt X C G (public X a) msg = ct ∧ H msg = k := by
  unfold recv
  cases hdec : decrypt X C a ct with
  | none => simp [reject,ok]
  | some msg =>
    cases r <;> cases e <;>
      simp [result,dec_finish_exact,ok,internal]
    by_cases q : ct = encrypt X C G (public X a) msg
    · simp [q,matches_iff]
    · have ne := mt (matches_iff ct _).mp q
      simp [ne,Ne.symm q,reject]

variable (honestC : honest X C G a)

include honestC in
theorem accepted_exact (ct : Bytes c) (k : Bytes 32) (r e : Bool) :
    recv X C G H a ct r e = (ok,k) ↔
      r = true ∧ e = true ∧
        ∃ msg, encrypt X C G (public X a) msg = ct ∧ H msg = k := by
  rw [recv_ok]
  constructor
  · rintro ⟨hr,he,msg,_,eq,key⟩
    exact ⟨hr,he,msg,eq,key⟩
  · rintro ⟨hr,he,msg,rfl,key⟩
    exact ⟨hr,he,msg,T6 X C G a honestC msg,rfl,key⟩

include honestC in
theorem honest_receipt (msg : Msg h) :
    recv X C G H a (encrypt X C G (public X a) msg) true true = (ok,H msg) :=
  (accepted_exact X C G H a honestC _ _ true true).mpr ⟨rfl,rfl,msg,rfl,rfl⟩

theorem failed_clears (ct : Bytes c) (r e : Bool)
    (bad : (recv X C G H a ct r e).1 ≠ ok) :
    (recv X C G H a ct r e).2 = zero 32 := by
  unfold recv at *
  cases hd : decrypt X C a ct with
  | none => rfl
  | some msg =>
    simp only [hd,dec_finish_exact,Bool.false_eq_true,if_false] at *
    split at bad <;> simp_all
    split at bad <;> simp_all

variable (decodeM : Bytes m → Msg h) (finish : Bytes m → Bool)

def send (ts : Tapes m) (valid : Bool) :=
  encBody valid ts (fun b => result X C G H a (decodeM b) (finish b))

/-- The selected message is determined by the 256 observations. No
    assumption about which entry wins or about the law of the draws. -/
theorem sender_image (ts : Tapes m) (valid : Bool) (ct : Bytes c) (k : Bytes 32)
    (sent : send X C G H a decodeM finish ts valid = (ok,ct,k)) :
    ∃ b, firstEligible (List.ofFn ts) = some b ∧ finish b = true ∧
      encrypt X C G (public X a) (decodeM b) = ct ∧ H (decodeM b) = k := by
  rw [send,enc_exact] at sent
  unfold encSpec at sent
  generalize List.ofFn ts = xs at sent ⊢
  cases valid with
  | false => simp [invalid,ok] at sent
  | true =>
    cases fails : xs.any Option.isNone with
    | true => simp [fails,random,ok] at sent
    | false =>
      cases hit : firstEligible xs with
      | none => simp [fails,hit,retry,ok] at sent
      | some b =>
        cases done : finish b with
        | false => simp [fails,hit,done,result,internal,ok] at sent
        | true =>
          simp [fails,hit,done,result] at sent
          exact ⟨b,rfl,done,sent⟩

include honestC in
theorem successful_exchange (ts : Tapes m) (valid : Bool) (ct : Bytes c) (k : Bytes 32)
    (sent : send X C G H a decodeM finish ts valid = (ok,ct,k)) :
    recv X C G H a ct true true = (ok,k) := by
  obtain ⟨b,_,_,rfl,rfl⟩ := sender_image X C G H a decodeM finish ts valid ct k sent
  exact honest_receipt X C G H a honestC _

#print axioms recv_ok
#print axioms accepted_exact
#print axioms honest_receipt
#print axioms failed_clears
#print axioms sender_image
#print axioms successful_exchange
end Chord.C90.Exchange
