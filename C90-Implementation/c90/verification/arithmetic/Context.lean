import Limits
import Montgomery

namespace Chord.C90.Context
open Chord.Layout Chord.C90.Montgomery

def checked (expected actual : List Nat)
    (label n salt pw sw mw cw w words p order half one two rr f : Nat) : Bool :=
  let B := 2^w
  let R := B^words
  expected == actual && p == modulus expected && order == p+1 &&
  2*half == p+1 && (w == 16 || w == 32) &&
  0 < words && 4*p < R && B^(words-1) ≤ p &&
  one == R%p && two == (2*R)%p && rr == (R*R)%p &&
  f < B && (1+f*p)%B == 0 &&
  (if label == 0 then salt == 8 else n + salt == 4*label+1) &&
  dimensions expected n salt pw sw mw cw ((4*n+salt+7)/8)

/-- The factor extracted from an accepted context meets the cancellation
    hypothesis of the Montgomery reduction theorem for arbitrary inputs. -/
theorem context_product {expected actual : List Nat}
    {label n salt pw sw mw cw w words p order half one two rr f y : Nat}
    (h : checked expected actual label n salt pw sw mw cw w words p order half one two rr f = true)
    (xs : List Nat) (len : xs.length = words) (hy : y < p)
    (ok : ∀ i ∈ xs, i < 2^w) :
    let r := reduce p (run (2^w) p f y xs 0)
    r < p ∧ ((2^w)^words * r)%p = (number (2^w) xs * y)%p := by
  simp only [checked, Bool.and_eq_true, beq_iff_eq] at h
  have fact : (1+f*p)%(2^w) = 0 := h.1.1.2
  have result := canonical xs fact hy ok
  rw [len] at result
  exact result

#print axioms context_product
end Chord.C90.Context
