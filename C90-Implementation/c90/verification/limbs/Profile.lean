import Machine
import Character
import FieldCertificates

namespace Chord.C90.Limbs
open Chord.C90.Montgomery Chord.Certificates

abbrev Layout (B words cap f p one rr : Nat) :=
  ((B=2^16 ∧ cap=65 ∧ (words=1 ∨ words=33 ∨ words=49 ∨ words=65)) ∨
   (B=2^32 ∧ cap=33 ∧ (words=1 ∨ words=17 ∨ words=25 ∨ words=33))) ∧
  0<B ∧ 0<words ∧ words≤cap ∧ p%4=3 ∧ 4*p<B^words ∧
  f<B ∧ (1+f*p)%B=0 ∧ one=B^words%p ∧ rr=(B^words*B^words)%p

/-- Arithmetic conclusions attached to one set of observed context values
    and its two public square/multiply schedules. The code-to-trace trust
    boundary is documented separately. -/
structure Profile (B words cap f p one rr : Nat) (inv leg : String) : Prop where
  prime : Prime p
  layout : Layout B words cap f p one rr
  add : ∀ {a b}, a<p → b<p →
    plusField (B^words) p a b < p ∧ plusField (B^words) p a b=(a+b)%p
  sub : ∀ {a b}, a<p → b<p →
    minusField (B^words) p a b < p ∧ minusField (B^words) p a b=(a+p-b)%p
  halve : ∀ {a}, a<p → halfField p a < p ∧ 2*halfField p a%p=a
  raw : ∀ {U : Nat} {ps xs ys : List Nat}, B*B ≤ U →
    good B ps → good B xs → good B ys → ps.length=words →
    xs.length=words → ys.length=words → number B ps=p → number B ys<p →
    law (B^words) p (number B xs) (number B ys) (memoryProduct U B f ps xs ys)
  enter : ∀ {a out}, law (B^words) p a rr out → out=encode (B^words) p a
  leave : ∀ {a out}, law (B^words) p (encode (B^words) p a) 1 out → out=a%p
  multiply : ∀ {a b out},
    law (B^words) p (encode (B^words) p a) (encode (B^words) p b) out →
    out=encode (B^words) p (a*b)
  inverse : ∀ {a out},
    Execution (B^words) p (encode (B^words) p a) one (readBits inv) out →
    (encode (B^words) p a=0 → out=0) ∧
    (encode (B^words) p a≠0 → ∀ {v}, law (B^words) p (encode (B^words) p a) out v → v=one)
  character : ∀ {a out},
    Execution (B^words) p (encode (B^words) p a) one (readBits leg) out →
    let code := legCode (B^cap) out one (encode (B^words) p a)
    (code=0 ↔ a%p=0) ∧ (code=1 ↔ a%p≠0 ∧ SquareClass a p) ∧
    (code = -1 ↔ a%p≠0 ∧ ¬ SquareClass a p)

theorem profile_laws {B words cap f p one rr : Nat} {inv leg : String}
    (prime : Prime p)
    (layout : Layout B words cap f p one rr)
    (ib : value 0 (readBits inv) = p-2)
    (lb : value 0 (readBits leg) = (p-1)/2) :
    Profile B words cap f p one rr inv leg := by
  obtain ⟨_,hb,wn,fit,h4,room,hf,factor,rone,rrsq⟩ := (show Layout B words cap f p one rr from layout)
  have spare : 2*p ≤ B^words := by omega
  have space : p ≤ B^cap := Nat.le_trans (by omega : p≤B^words) (Nat.pow_le_pow_right hb fit)
  have odd : p%2 = 1 := by omega
  have three : 3≤p := by omega
  refine ⟨prime, layout, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro a b ha hb'
    exact plus_field ha hb' spare
  · intro a b ha hb'
    exact minus_field ha hb' spare
  · intro a ha
    exact half_field ha odd
  · intro U ps xs ys hu hp hx hy pl xl yl pm yb
    cases words with
    | zero => omega
    | succ n =>
      subst p
      exact memory_exact hu hf hp hx hy pl xl yl spare factor yb
  · intro a out trace
    rw [rrsq] at trace
    exact mont factor trace
  · intro a out trace
    exact norm factor trace
  · intro a b out trace
    exact mul_encoded factor trace
  · intro a out trace
    rw [rone] at trace ⊢
    refine ⟨inverse_zero three factor trace ib, ?_⟩
    intro nz v back
    exact inverse_nonzero prime factor trace ib nz back
  · intro a out trace
    rw [rone] at trace ⊢
    exact legendre_exact prime h4 factor space trace lb

theorem tiny_prime : Prime 419 := (smallCheck_sound (q:=419) (by decide +kernel)).1

#print axioms tiny_prime
#print axioms profile_laws
end Chord.C90.Limbs
