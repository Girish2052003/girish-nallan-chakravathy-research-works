import Limits

/-! Byte API for deterministic Chord v1. The input tape and message
    are supplied by the caller. A deterministic XOF with fixed output
    width, the action and coefficient validation remain parameters. -/
namespace Chord.API
open ChordWire Chord.Concrete Chord.Transcript

structure Profile where
  label : Fin 65536
  h : Nat
  n : Nat
  salt : Nat
  pw : Nat
  sw : Nat
  mw : Nat
  cw : Nat
  gw : Nat
  pkFits : h+1 ≤ 256^pw
  skFits : 16^n ≤ 256^sw
  msgFits : (h+1)*(h+1) ≤ 256^mw
  ctFits : limit h (2^salt) ≤ 256^cw
  gFits : 16^n * 2^salt ≤ 256^gw

/-- An output integer represents the big-endian value of exactly w bytes. -/
abbrev XOF := (w : Nat) → Bytes → Fin (256^w)

variable (P : Profile) {Γ : Type} (X : Action P.h Γ)
  (toAction : (Fin P.n → Int) → Γ) (valid : Digit P.h → Bool) (xof : XOF)

def vector (t : Fin (16^P.n)) (i : Fin P.n) := exponent t.val (P.n-1-i.val)

theorem vector_range (t : Fin (16^P.n)) (i : Fin P.n) :
    -8 ≤ vector P t i ∧ vector P t i ≤ 7 := signed_range _ _

def packM (m : Msg P.h) : Nat := (P.h+1)*m.1.val + m.2.val

theorem packM_bound (m : Msg P.h) : packM P m < (P.h+1)*(P.h+1) :=
  append_bound m.1.isLt m.2.isLt

def unpackM (n : Nat) : Msg P.h := (lowDigit P.h (n/(P.h+1)), lowDigit P.h n)

theorem unpackM_packM (m : Msg P.h) : unpackM P (packM P m) = m := by
  apply Prod.ext <;> apply Fin.ext
  · change ((P.h+1)*m.1.val + m.2.val)/(P.h+1) % (P.h+1) = m.1.val
    rw [Nat.mul_add_div (Nat.succ_pos _), Nat.div_eq_of_lt m.2.isLt, Nat.add_zero,
      Nat.mod_eq_of_lt m.1.isLt]
  · change ((P.h+1)*m.1.val + m.2.val) % (P.h+1) = m.2.val
    rw [Nat.mul_add_mod,Nat.mod_eq_of_lt m.2.isLt]

def readFin (w b : Nat) (bs : Bytes) : Option (Fin b) :=
  if e : bs.length = w ∧ decode bs < b then some ⟨decode bs,e.2⟩ else none

theorem readFin_exact {b w : Nat} (n : Fin b) (fits : b ≤ 256^w) :
    readFin w b (encode w n.val) = some n := by
  unfold readFin
  have eq := decode_encode w n.val (Nat.lt_of_lt_of_le n.isLt fits)
  rw [dif_pos (show (encode w n.val).length = w ∧ decode (encode w n.val) < b
    from ⟨length_encode _ _,eq.symm ▸ n.isLt⟩)]
  exact congrArg some (Fin.ext eq)

theorem readFin_canonical {b w : Nat} (n : Fin b) (bs : Bytes)
    (ok : readFin w b bs = some n) : encode w n.val = bs := by
  unfold readFin at ok
  split at ok
  · rename_i h
    rw [← Option.some.inj ok]
    change encode w (decode bs) = bs
    rw [← h.1]
    exact encode_decode bs
  · contradiction

def keyPair (t : Fin (16^P.n)) : Bytes × Bytes :=
  (encode P.pw (public X (toAction (vector P t))).val, encode P.sw t.val)

def generated (t : Fin (16^P.n)) := (public X (toAction (vector P t))).val ≠ 0

def coins (u : Digit P.h) (m : Msg P.h) : Γ × Fin (2^P.salt) :=
  let raw := (xof P.gw (frame P.label 71 P.pw P.mw u.val (packM P m))).val
  let t : Fin (16^P.n) := ⟨tape P.n P.salt raw, Nat.mod_lt _ (by exact Nat.pow_pos (by decide))⟩
  (toAction (vector P t),⟨raw % 2^P.salt,Nat.mod_lt _ (by exact Nat.pow_pos (by decide))⟩)

def derive (u : Digit P.h) (m : Msg P.h) : Bytes :=
  encode 32 (xof 32 (frame P.label 72 P.pw P.mw u.val (packM P m))).val

def emitBytes (u : Digit P.h) (m : Msg P.h) : Bytes × Bytes :=
  (encrypt X (codec P.h (2^P.salt) P.cw valid) (coins P toAction xof u) u m,
    derive P xof u m)

def encaps (pk message : Bytes) : Option (Bytes × Bytes) := do
  let u ← readFin P.pw (P.h+1) pk
  if u.val = 0 ∨ valid u ≠ true then none else
    let m ← read P.mw ((P.h+1)*(P.h+1)) message
    some (emitBytes P X toAction valid xof u (unpackM P m))

def decapsBytes (sk ct : Bytes) : Option Bytes := do
  let t ← readFin P.sw (16^P.n) sk
  let a := toAction (vector P t)
  let u := public X a
  if u.val = 0 then none else
    decaps X (codec P.h (2^P.salt) P.cw valid) (coins P toAction xof u) (derive P xof u) a ct

variable (complete : ∀ b, valid (public X b) = true) (t : Fin (16^P.n))
  (good : generated P X toAction t)

include complete good in
theorem encaps_generated (m : Msg P.h) :
    encaps P X toAction valid xof (keyPair P X toAction t).1 (encode P.mw (packM P m)) =
      some (emitBytes P X toAction valid xof (public X (toAction (vector P t))) m) := by
  unfold generated at good
  simp [encaps,keyPair,readFin_exact _ P.pkFits,read_encode (packM_bound P m) P.msgFits,
    good, complete,unpackM_packM]

include complete good in
theorem accepted (ct k : Bytes) :
    decapsBytes P X toAction valid xof (keyPair P X toAction t).2 ct = some k ↔
      ∃ m, emitBytes P X toAction valid xof (public X (toAction (vector P t))) m = (ct,k) := by
  unfold generated at good
  simp [decapsBytes,keyPair,readFin_exact _ P.skFits,good,
    accepted_bytes X valid complete P.ctFits,emitBytes]

include complete good in
theorem agreement (m : Msg P.h) :
    ∃ ct k, ct.length = P.cw ∧ k.length = 32 ∧
      encaps P X toAction valid xof (keyPair P X toAction t).1 (encode P.mw (packM P m)) =
        some (ct,k) ∧ decapsBytes P X toAction valid xof (keyPair P X toAction t).2 ct = some k := by
  let out := emitBytes P X toAction valid xof (public X (toAction (vector P t))) m
  refine ⟨out.1,out.2,length_encode _ _,length_encode _ _,?_,?_⟩
  · exact encaps_generated P X toAction valid xof complete t good m
  · exact (accepted P X toAction valid xof complete t good out.1 out.2).mpr ⟨m,rfl⟩

include complete good in
theorem accepted_exact (ct k : Bytes) :
    decapsBytes P X toAction valid xof (keyPair P X toAction t).2 ct = some k ↔
      ∃ msg, encaps P X toAction valid xof (keyPair P X toAction t).1 msg = some (ct,k) := by
  rw [accepted P X toAction valid xof complete t good]
  constructor
  · rintro ⟨m,e⟩
    exact ⟨encode P.mw (packM P m),
      (encaps_generated P X toAction valid xof complete t good m).trans (congrArg some e)⟩
  · rintro ⟨msg,e⟩
    unfold generated at good
    cases r : read P.mw ((P.h+1)*(P.h+1)) msg with
    | none => simp [encaps,keyPair,readFin_exact _ P.pkFits, good, complete,r] at e
    | some n =>
      refine ⟨unpackM P n,?_⟩
      simpa [encaps,keyPair,readFin_exact _ P.pkFits, good, complete,r] using e

theorem bad_pk (pk msg : Bytes) (bad : readFin P.pw (P.h+1) pk = none) :
    encaps P X toAction valid xof pk msg = none := by simp [encaps,bad]

theorem bad_sk (sk ct : Bytes) (bad : readFin P.sw (16^P.n) sk = none) :
    decapsBytes P X toAction valid xof sk ct = none := by simp [decapsBytes,bad]

theorem identity_pk (msg : Bytes) :
    encaps P X toAction valid xof (encode P.pw 0) msg = none := by
  have zero := readFin_exact (⟨0,Nat.succ_pos P.h⟩ : Digit P.h) P.pkFits
  simp only [Fin.val_mk] at zero
  simp [encaps,zero]

set_option maxHeartbeats 1500000
set_option maxRecDepth 8192
open Chord.Layout

def profileTiny : Profile :=
  ⟨0,radius [3,5,7],3,8,1,2,2,4,3,
    by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel⟩

def profile128 : Profile :=
  ⟨128,radius factors128,75,438,65,38,130,250,93,
    by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel⟩

def profile192 : Profile :=
  ⟨192,radius factors192,104,665,97,52,194,374,136,
    by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel⟩

def profile256 : Profile :=
  ⟨256,radius factors256,131,894,129,66,258,498,178,
    by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel,by decide +kernel⟩

#print axioms vector_range
#print axioms packM_bound
#print axioms unpackM_packM
#print axioms readFin_exact
#print axioms readFin_canonical
#print axioms encaps_generated
#print axioms accepted
#print axioms agreement
#print axioms accepted_exact
#print axioms bad_pk
#print axioms bad_sk
#print axioms identity_pk
#print axioms profileTiny
#print axioms profile128
#print axioms profile192
#print axioms profile256
end Chord.API
