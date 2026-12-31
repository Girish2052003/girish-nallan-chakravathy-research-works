import LowBits
import Parameters

/-! Instantiation for the three exact profiles. No computational
    assumption occurs here. The checked result is an upper bound on
    individual probabilities for randomized encryption. -/
namespace Chord.ProfileSpread
open Chord.Certificates Chord.Listed Chord.PrimeGeneration Chord.IdealModel
open Chord.Tapes Chord.Counting Chord.DistributionProfile Chord.Randomized
open scoped Classical
noncomputable section

/-- All source widths and arithmetic facts are separate from the
    hypotheses concerning ideal classes and oriented coefficients. -/
structure Arithmetic (d : Params) (top last width exponent : ℕ) : Prop where
  valid : Valid d
  primes : PrimeList d.qs
  listed : generated top last = d.qs
  covered : top ≤ 739
  width_eq : d.n = width
  exponent_eq : d.n+d.s = exponent+1
  budget : 4*d.t = exponent

theorem data128 : Arithmetic p128 379 701 75 512 :=
  ⟨valid128,primes128,generated128,by decide,rfl,rfl,rfl⟩
theorem data192 : Arithmetic p192 569 607 104 768 :=
  ⟨valid192,primes192,generated192,by decide,rfl,rfl,rfl⟩
theorem data256 : Arithmetic p256 739 911 131 1024 :=
  ⟨valid256,primes256,generated256,by decide,rfl,rfl,rfl⟩

structure Claims (d : Params) (width exponent : ℕ) {Γ : Type} [AddCommGroup Γ]
    (X : Action d.h Γ) (act : Tape d.n → Γ) : Prop where
  oriented : Spread.LowDistinct X act
  fixed : ∀ (u : Upper d.n) (y : Digit d.h),
    mass (fun a : Lower d.n => public X (act (combine u a))) y ≤ 2/(2^width : ℚ)
  folded : ∀ y, mass (Spread.pub X act) y ≤ 2/(2^width : ℚ)
  zero : mass (Spread.pub X act) 0 ≤ 1/(2^width : ℚ)
  retry : mass (drawKey d X act) none ≤ (1/(2^width : ℚ))^2
  ciphertext : ∀ u m ct, mass (randomBytes X act d.cw u m : Coin d.n d.s → _) ct ≤
    1/(2^exponent : ℚ)

variable {d : Params} {top last width exponent : ℕ}

/-- An externally provided tape implementation can be used after
    establishing its agreement on oriented coefficients. -/
theorem derive (data : Arithmetic d top last width exponent)
    {Γ J : Type} [AddCommGroup Γ] [CommMonoid J]
    {L : Laws (modulus d.qs) Γ J} (D : Directions L (primeAt d.qs data.valid.count))
    (X : Action d.h Γ) (free : Function.Injective X.A)
    (act : Tape d.n → Γ) (ok : ∀ t, X.A (act t) = X.A (D.tapeClass t)) :
    Claims d width exponent X act := by
  have low := LowBits.transfer D data.primes X free act ok
  have v := data.valid
  rw [← data.width_eq]
  exact ⟨low,LowBits.fixed_upper X act low,Spread.public_mass X act low,
    Spread.zero_mass X act low,(key_retry d X act v low).2.1,
    fun u m ct => Spread.spread X act low u m ct v.ctFits data.exponent_eq⟩

structure Result (d : Params) (top last width exponent : ℕ) : Prop where
  data : Arithmetic d top last width exponent
  generation : ∃ xs, Scan top 3 xs ∧ xs ++ [last] = d.qs
  factors : ∀ i, let q := primeAt d.qs data.valid.count i
                 q.Prime ∧ q%2 = 1 ∧ q ∣ modulus d.qs + 1 ∧ q.Coprime (modulus d.qs)
  distinct : Function.Injective (primeAt d.qs data.valid.count)
  products : ∀ s : Finset (Fin d.n), s.Nonempty →
    let N := ∏ i ∈ s, primeAt d.qs data.valid.count i
    Squarefree N ∧ 1 < N ∧ N < modulus d.qs
  claims : ∀ {Γ J : Type} [AddCommGroup Γ] [CommMonoid J]
    (L : Laws (modulus d.qs) Γ J) (D : Directions L (primeAt d.qs data.valid.count))
    (X : Action d.h Γ), Function.Injective X.A → Claims d width exponent X D.tapeClass

theorem package (data : Arithmetic d top last width exponent) :
    Result d top last width exponent where
  data := data
  generation := (generated_iff data.covered _).mp data.listed
  factors := fun i =>
    ⟨prime_at data.primes _ i,odd_at data.primes _ i,divides_order data.primes _ i,
      coprime_to_modulus data.primes _ i⟩
  distinct := unique_at data.primes _
  products := fun s ne =>
    ⟨selected_squarefree data.primes _ s,selected_large data.primes _ ne,
      selected_small data.primes _ s⟩
  claims := fun _ D X free => derive data D X free D.tapeClass (fun _ => rfl)

theorem profile128 : Result p128 379 701 75 512 := package data128
theorem profile192 : Result p192 569 607 104 768 := package data192
theorem profile256 : Result p256 739 911 131 1024 := package data256

#print axioms data128
#print axioms data192
#print axioms data256
#print axioms derive
#print axioms package
#print axioms profile128
#print axioms profile192
#print axioms profile256
end
end Chord.ProfileSpread
