import Bridge
import Transcript

/-! Exact bounds for the three Round 18 Chord profiles. The lists are
    used only to calculate dimensions, with no primality hypothesis. -/
namespace Chord.Layout
open ChordWire Chord.Concrete
def modulus (qs : List Nat) := 4 * qs.foldl (· * ·) 1 - 1
def through379 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379]
def factors128 := through379 ++ [701]
def through569 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379, 383, 389, 397, 401, 409, 419, 421, 431, 433, 439, 443, 449, 457, 461, 463, 467, 479, 487, 491, 499, 503, 509, 521, 523, 541, 547, 557, 563, 569]
def factors192 := through569 ++ [607]
def through739 : List Nat := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173, 179, 181, 191, 193, 197, 199, 211, 223, 227, 229, 233, 239, 241, 251, 257, 263, 269, 271, 277, 281, 283, 293, 307, 311, 313, 317, 331, 337, 347, 349, 353, 359, 367, 373, 379, 383, 389, 397, 401, 409, 419, 421, 431, 433, 439, 443, 449, 457, 461, 463, 467, 479, 487, 491, 499, 503, 509, 521, 523, 541, 547, 557, 563, 569, 571, 577, 587, 593, 599, 601, 607, 613, 617, 619, 631, 641, 643, 647, 653, 659, 661, 673, 677, 683, 691, 701, 709, 719, 727, 733, 739]
def factors256 := through739 ++ [911]

def radius (qs : List Nat) := (modulus qs - 1)/2

def minimal (bound width : Nat) : Bool :=
  0 < width && 256^(width-1) < bound && bound ≤ 256^width

def dimensions (qs : List Nat) (n s pw sw mw cw gw : Nat) : Bool :=
  let h := radius qs
  let B := h+1
  qs.length == n && modulus qs == 2*h+1 &&
  minimal B pw && minimal (16^n) sw && minimal (B^2) mw &&
  minimal (limit h (2^s)) cw && minimal (16^n * 2^s) gw

def profile (qs : List Nat) (label n s pw sw mw cw gw : Nat) : Bool :=
  n + s == 4*label + 1 && dimensions qs n s pw sw mw cw gw

set_option maxRecDepth 8192
set_option maxHeartbeats 1500000

theorem widthsTiny : dimensions [3,5,7] 3 8 1 2 2 4 3 = true := by decide +kernel
theorem widths128 : profile factors128 128 75 438 65 38 130 250 93 = true := by decide +kernel
theorem widths192 : profile factors192 192 104 665 97 52 194 374 136 = true := by decide +kernel
theorem widths256 : profile factors256 256 131 894 129 66 258 498 178 = true := by decide +kernel

/-- Functional correctness and exact acceptance, parametrized by the
    action, the sender validator, the coins and the key derivation. -/
def exchange (h S w : Nat) : Prop :=
  ∀ {Γ K : Type} (X : Action h Γ) (valid : Digit h → Bool)
    (G : Msg h → Γ × Fin S) (H : Msg h → K) (a : Γ),
    (∀ b, valid (public X b) = true) →
    (∀ m, decaps X (codec h S w valid) G H a
      (encrypt X (codec h S w valid) G (public X a) m) = some (H m)) ∧
    (∀ (bs : Bytes) (k : K), decaps X (codec h S w valid) G H a bs = some k ↔
      ∃ m, encrypt X (codec h S w valid) G (public X a) m = bs ∧ H m = k)

theorem specialize {h S w : Nat} (cap : limit h S ≤ 256^w) : exchange h S w := by
  intro Γ K X valid G H a complete
  exact ⟨honest_bytes X valid complete cap G H a, accepted_bytes X valid complete cap G H a⟩

theorem tiny : exchange (radius [3,5,7]) (2^8) 4 := specialize (by decide +kernel)
theorem v128 : exchange (radius factors128) (2^438) 250 := specialize (by decide +kernel)
theorem v192 : exchange (radius factors192) (2^665) 374 := specialize (by decide +kernel)
theorem v256 : exchange (radius factors256) (2^894) 498 := specialize (by decide +kernel)

#print axioms widthsTiny
#print axioms widths128
#print axioms widths192
#print axioms widths256
#print axioms specialize
#print axioms tiny
#print axioms v128
#print axioms v192
#print axioms v256
end Chord.Layout
