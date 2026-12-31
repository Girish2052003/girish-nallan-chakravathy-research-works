import Arithmetic
import FieldCertificates

/-! Complete public profile snapshots from the separately rebuilt field
objects. Lean checks the mathematical meaning of the extracted integers.
The binary decoder and the extraction of those integers remain trusted. -/
namespace Chord.C90.Trace.Ranges
open Chord.Certificates Chord.OrderCheck

structure Setup where
  mode : Nat
  tag : Nat
  words : Nat
  bits : Nat
  salt : Nat
  pk : Nat
  sk : Nat
  ct : Nat
  m : Nat
  p : Nat
  order : Nat
  half : Nat
  one : Nat
  two : Nat
  rr : Nat
  factor : Nat
  factors : List Nat

def matchesSetup (s : Setup) : Bool :=
  let radix := 2^(s.words*s.mode)
  decide (
    (s.mode = 16 ∨ s.mode = 32) ∧
    ((s.tag = 128 ∧ s.factors = factors128 ∧ s.pk = 65 ∧ s.sk = 38 ∧ s.ct = 250 ∧ s.m = 130) ∨
     (s.tag = 192 ∧ s.factors = factors192 ∧ s.pk = 97 ∧ s.sk = 52 ∧ s.ct = 374 ∧ s.m = 194) ∨
     (s.tag = 256 ∧ s.factors = factors256 ∧ s.pk = 129 ∧ s.sk = 66 ∧ s.ct = 498 ∧ s.m = 258)) ∧
    s.p = modulus s.factors ∧
    s.p+1 = s.order ∧ 2*s.half = s.order ∧
    s.factors.length+s.salt = 4*s.tag+1 ∧ s.factors.length ≤ 131 ∧
    0 < s.bits ∧ 2^(s.bits-1) ≤ s.p ∧ s.p < 2^s.bits ∧
    s.words = (s.bits+s.mode-1) / s.mode ∧ s.words ≤ (1030+s.mode-1) / s.mode ∧
    s.bits+2 ≤ s.words*s.mode ∧ (s.bits+7)/8 ≤ 129 ∧
    s.one = radix % s.p ∧ s.two = (2*radix) % s.p ∧ s.rr = (radix*radix) % s.p ∧
    s.factor < 2^s.mode ∧ (s.factor*s.p+1) % (2^s.mode) = 0)

def Fittings (rows : List Setup) : Prop :=
  ∀ s ∈ rows, matchesSetup s = true ∧ Prime s.p ∧ PrimeList s.factors

theorem fit_setup {rows : List Setup} (ok : rows.all matchesSetup = true) : Fittings rows := by
  intro s mem
  have good := List.all_eq_true.mp ok s mem
  refine ⟨good, ?_⟩
  unfold matchesSetup at good
  simp only [decide_eq_true_eq] at good
  rw [good.2.2.1]
  rcases good.2.1 with h|h|h <;> rw [h.2.1]
  · exact ⟨p128, primes128⟩
  · exact ⟨p192, primes192⟩
  · exact ⟨p256, primes256⟩

#print axioms fit_setup
end Chord.C90.Trace.Ranges
