import Translation

/-! Composition through Chord.T4. The array action is an explicit
    parameter. Only the two inputs used by each successful call need
    agreement with the abstract action. This file does not establish
    the isogeny computation or the success of its sampling routine. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

variable {h : ℕ}

structure Constants (c : FieldCtx h) where
  unit : List ℕ
  unitFits : Fits c unit
  unitVal : number c.B unit=1
  zero : List ℕ
  zeroFits : Fits c zero
  zeroVal : number c.B zero=0
  square : List ℕ
  squareFits : Fits c square
  squareVal : number c.B square=c.rr
  modulus : List ℕ
  halfOrder : Words c modulus (h+1)

def midpoint (c : FieldCtx h) (u v : List ℕ) : Buffers :=
  (halve c (add c u v),halve c (sub c u v))

def foldedPair (c : FieldCtx h) (d : Constants c) (u v : List ℕ) : Buffers :=
  let t := midpoint c u v
  (foldArray c d.unit t.1,foldArray c d.unit t.2)

variable {c : FieldCtx h} {u v peer : List ℕ} {a b : R h}

theorem midpoint_exact (ru : Represents c u a) (rv : Represents c v b) :
    Represents c (midpoint c u v).1 (Chord.mid (a,b)).1 ∧
    Represents c (midpoint c u v).2 (Chord.mid (a,b)).2 :=
  ⟨encoded_half (encoded_add ru rv),encoded_half (encoded_sub ru rv)⟩

theorem pair_exact (d : Constants c) (ru : Represents c u a) (rv : Represents c v b) :
    Message c (foldedPair c d u v) (Chord.chord (a,b)) := by
  have mid := midpoint_exact ru rv
  exact ⟨fold_exact mid.1 d.unitFits d.unitVal,fold_exact mid.2 d.unitFits d.unitVal⟩

theorem peer_exact {x : Digit h} (d : Constants c) (known : Plain c peer x) :
    Represents c (mul c (peer.take c.n) d.square) (Chord.lift x) := by
  have small : x.val < 2*h+1 := by have := ZMod.val_lt x; omega
  have layout := c.spec.layout
  have space := layout.2.2.2.2.2.1
  have size := known.size
  have val := known.val
  have prefixResult := active_prefix layout.2.1 known.limbs
    (by rw [size]; exact layout.2.2.2.1)
    (by rw [val]; omega : number c.B peer<c.B^c.n)
  have out := prefixResult.2.2.1.trans val
  have raw : Fits c (peer.take c.n) :=
    ⟨prefixResult.1,prefixResult.2.1,by rw [out]; exact small⟩
  apply enter_exact raw _ d.squareFits d.squareVal
  rw [Chord.lift,ZMod.val_cast_of_lt small,out]

abbrev ArrayAction := List ℕ → List ℕ

def derivePad (c : FieldCtx h) (d : Constants c) (sender : Bool)
    (peer : List ℕ) (act : ArrayAction) : Buffers :=
  let x := mul c (peer.take c.n) d.square
  let y := sub c d.zero x
  let u := act x
  let v := act y
  foldedPair c d u (if sender then sub c d.zero v else v)

variable {Γ : Type} [AddCommGroup Γ]

structure ActionAt (c : FieldCtx h) (X : Chord.Action h Γ) (g : Γ)
    (digit : Digit h) (act : ArrayAction) : Prop where
  direct : ∀ {xs}, Represents c xs (Chord.lift digit) →
    Represents c (act xs) (X.act g (Chord.lift digit))
  twisted : ∀ {xs}, Represents c xs (-Chord.lift digit) →
    Represents c (act xs) (X.act g (-Chord.lift digit))

variable {X : Chord.Action h Γ} {act : ArrayAction} {g k : Γ} {digit : Digit h}

theorem derive_exact (d : Constants c) (known : Plain c peer digit)
    (ok : ActionAt c X g digit act) (send : Bool) :
    Message c (derivePad c d send peer act)
      (if send then Chord.sender X g digit else Chord.receiver X g digit) := by
  have raw := peer_exact d known
  have zero := encoded_zero d.zeroFits d.zeroVal
  have flipped := encoded_sub zero raw
  rw [zero_sub] at flipped
  have a := ok.direct raw
  have b := ok.twisted flipped
  cases send with
  | false => exact pair_exact d a b
  | true =>
    have neg := encoded_sub zero b
    rw [zero_sub] at neg
    exact pair_exact d a neg

theorem sender_array (d : Constants c) (known : Plain c peer (Chord.public X g))
    (ok : ActionAt c X k (Chord.public X g) act) :
    Message c (derivePad c d true peer act) (Chord.target X g k) := by
  have result := derive_exact d known ok true
  simpa only [if_true,Chord.T4_sender] using result

theorem receiver_array (d : Constants c) (known : Plain c peer (Chord.public X k))
    (ok : ActionAt c X g (Chord.public X k) act) :
    Message c (derivePad c d false peer act) (Chord.target X g k) := by
  have result := derive_exact d known ok false
  simpa only [Bool.false_eq_true,if_false,Chord.T4_receiver] using result

theorem pad_roundtrip (d : Constants c) {pk eph : List ℕ} {send receive : ArrayAction}
    {buf : Buffers} {msg : Msg h}
    (recipient : Plain c pk (Chord.public X g)) (sender : Plain c eph (Chord.public X k))
    (okSend : ActionAt c X k (Chord.public X g) send)
    (okReceive : ActionAt c X g (Chord.public X k) receive)
    (input : Message c buf msg) :
    let s := derivePad c d true pk send
    let r := derivePad c d false eph receive
    s=r ∧ restorePair c d.modulus (translatePair c d.modulus buf s) r = buf := by
  have tx := sender_array d recipient okSend
  have rx := receiver_array d sender okReceive
  have same := message_unique tx rx
  refine ⟨same,?_⟩
  rw [← same]
  exact translation_inverse d.halfOrder input tx

#print axioms midpoint_exact
#print axioms pair_exact
#print axioms peer_exact
#print axioms derive_exact
#print axioms sender_array
#print axioms receiver_array
#print axioms pad_roundtrip
end Chord.C90.ZWords
