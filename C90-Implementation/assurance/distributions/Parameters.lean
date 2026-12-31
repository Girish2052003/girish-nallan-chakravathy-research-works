import Spread
import MessageDraw
import Certificates

/-! Numeric side conditions for the three Round 18 profiles. -/
namespace Chord.DistributionProfile
open Chord.Certificates Chord.Concrete Chord.MessageDraw Chord.Tapes Chord.Counting
open scoped Classical
noncomputable section

/-- Mirror the public leading-byte mask loop. Starting with 255,
    eight divisions by two always suffice to reach zero. -/
def shrink (top : ℕ) : ℕ → ℕ → ℕ
  | 0,m => m
  | r+1,m => if 0 < m ∧ top ≤ m/2 then shrink top r (m/2) else m

structure Params where
  t : ℕ
  qs : List ℕ
  n : ℕ
  s : ℕ
  pw : ℕ
  sw : ℕ
  mw : ℕ
  cw : ℕ
  gw : ℕ
  mask : ℕ
  exponent : ℕ
  keyDiscard : ℕ
  gDiscard : ℕ
  mDiscard : ℕ

namespace Params
def h (d : Params) := (modulus d.qs - 1) / 2
def L (d : Params) := 2^d.exponent
def top (d : Params) := size d.h / 256^(d.mw-1)
def gamma (d : Params) := 4*d.t
end Params

def p128 : Params := ⟨128,factors128,75,438,65,38,130,250,93,31,1037,4,6,3⟩
def p192 : Params := ⟨192,factors192,104,665,97,52,194,374,136,127,1551,0,7,1⟩
def p256 : Params := ⟨256,factors256,131,894,129,66,258,498,178,1,2057,4,6,7⟩

structure Valid (d : Params) : Prop where
  radius : 2*d.h+1 = modulus d.qs
  count : d.qs.length = d.n
  nonempty : 0 < d.n
  pkFits : d.h+1 ≤ 256^d.pw
  msgFits : size d.h ≤ 256^d.mw
  ctFits : limit d.h (2^d.s) ≤ 256^d.cw
  keyWidth : 2^d.keyDiscard * 16^d.n = 256^d.sw
  gWidth : 2^d.gDiscard * (16^d.n*2^d.s) = 256^d.gw
  keyMask : d.keyDiscard = 4*(d.n%2)
  gLength : d.gw = (4*d.n+d.s+7)/8
  mWidth : 2^d.mDiscard * d.L = 256^d.mw
  mMask : shrink d.top 8 255 = d.mask
  topNonzero : 0 < d.top
  mRange : d.L = (d.mask+1)*256^(d.mw-1)
  room : size d.h ≤ d.L
  tight : d.L ≤ 2*size d.h
  budget : d.n+d.s = 4*d.t+1

set_option maxRecDepth 8192
set_option maxHeartbeats 3000000

theorem valid128 : Valid p128 := by constructor <;> decide +kernel
theorem valid192 : Valid p192 := by constructor <;> decide +kernel
theorem valid256 : Valid p256 := by constructor <;> decide +kernel

variable (d : Params)

abbrev MessageInput := Fin (2^d.mDiscard*d.L)
abbrev KeyInput := Fin (2^d.keyDiscard*16^d.n)
abbrev GInput := Fin (2^d.gDiscard*(16^d.n*2^d.s))

theorem input_widths (v : Valid d) :
    Fintype.card (MessageInput d) = 256^d.mw ∧
    Fintype.card (KeyInput d) = 256^d.sw ∧
    Fintype.card (GInput d) = 256^d.gw := by
  simp only [MessageInput,KeyInput,GInput,Fintype.card_fin]
  exact ⟨v.mWidth,v.keyWidth,v.gWidth⟩

def drawMessage :=
  (bytesDraw d.h (2^d.mDiscard) (by exact Nat.pow_pos (by decide) : 0 < d.L) :
    List.Vector (MessageInput d) 256 → Option (Msg d.h))

theorem message_law (r : Option (Msg d.h)) :
    mass (drawMessage d) r =
      mass (decodeDraw d.h : List.Vector (Fin d.L) 256 → _) r :=
  bytes_law d.h (Nat.pow_pos (by decide)) (Nat.pow_pos (by decide)) r

theorem message_retry (v : Valid d) :
    mass (drawMessage d) none = (((d.L-size d.h : ℕ) : ℚ)/d.L)^256 ∧
    mass (drawMessage d) none ≤ (1/2 : ℚ)^256 ∧ mass (drawMessage d) none < 1 := by
  rw [message_law]
  exact ⟨retry v.room 256,retry_at_most_half_power v.room v.tight 256,live v.room (by decide)⟩

theorem message_uniform (v : Valid d) (m : Msg d.h) :
    mass (drawMessage d) (some m) / (1 - mass (drawMessage d) none) =
      1 / (Fintype.card (Msg d.h) : ℚ) := by
  rw [message_law,message_law]
  exact MessageDraw.conditional v.room m (by decide)

variable {Γ : Type} [AddCommGroup Γ] (X : Action d.h Γ) (act : Tape d.n → Γ)

def drawKey (xs : List.Vector (KeyInput d) 2) :=
  Rejection.pick (Spread.eligible X act) 2 (xs.map
    (fun x => (trim (nibbleEquiv d.n) (2^d.keyDiscard) (Nat.pow_pos (by decide)) x).1))

theorem key_law (r : Option (Tape d.n)) :
    mass (drawKey d X act) r = mass (Rejection.pick (Spread.eligible X act) 2) r :=
  trim_batch (trim (nibbleEquiv d.n) (2^d.keyDiscard) (Nat.pow_pos (by decide))) 2 _ r

theorem key_retry (v : Valid d) (distinct : Spread.LowDistinct X act) :
    mass (drawKey d X act) none = (mass (Spread.pub X act) 0)^2 ∧
    mass (drawKey d X act) none ≤ (1 / (2^d.n : ℚ))^2 ∧ mass (drawKey d X act) none < 1 := by
  rw [key_law]
  exact ⟨Spread.retry_exact X act 2,Spread.retry_bound X act distinct 2,
    Spread.keygen_live X act distinct v.nonempty⟩

theorem key_uniform (t : Tape d.n) (ok : Spread.pub X act t ≠ 0) :
    mass (drawKey d X act) (some t) / (1 - mass (drawKey d X act) none) =
      1 / (Fintype.card (Rejection.Yes (Spread.eligible X act)) : ℚ) := by
  rw [key_law,key_law]
  exact Spread.keygen_conditional X act t ok

theorem independent_draws (r : Option (Tape d.n)) (m : Option (Msg d.h)) :
    mass (fun v : List.Vector (KeyInput d) 2 × List.Vector (MessageInput d) 256 =>
      (drawKey d X act v.1,drawMessage d v.2)) (r,m) =
      mass (drawKey d X act) r * mass (drawMessage d) m :=
  mass_product _ _ _ _

theorem spread (v : Valid d) (distinct : Spread.LowDistinct X act)
    (u : Digit d.h) (m : Msg d.h) (ct : ChordWire.Bytes) :
    mass (Randomized.randomBytes X act d.cw u m : Coin d.n d.s → _) ct ≤
      1 / (2^(4*d.t) : ℚ) := Spread.spread X act distinct _ _ _ v.ctFits v.budget

#print axioms valid128
#print axioms valid192
#print axioms valid256
#print axioms input_widths
#print axioms message_law
#print axioms message_retry
#print axioms message_uniform
#print axioms key_law
#print axioms key_retry
#print axioms key_uniform
#print axioms independent_draws
#print axioms spread
end
end Chord.DistributionProfile
