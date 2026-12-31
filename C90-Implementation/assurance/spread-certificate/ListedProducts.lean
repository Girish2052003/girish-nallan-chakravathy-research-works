import Generated
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Data.Nat.Squarefree

/-! Any nonempty subset of listed directions has a squarefree product
    strictly between one and the field modulus. No primality test for
    the (much larger) modulus is needed for this implication. -/
namespace Chord.Listed
open Chord.Certificates

variable {qs : List ℕ} {n : ℕ}

def primeAt (qs : List ℕ) (len : qs.length = n) (i : Fin n) : ℕ :=
  qs.get (Fin.cast len.symm i)

theorem product_all (len : qs.length = n) : (∏ i, primeAt qs len i) = qs.prod := by
  subst n
  exact Fin.prod_univ_getElem qs

theorem divisor (len : qs.length = n) (s : Finset (Fin n)) :
    (∏ i ∈ s, primeAt qs len i) ∣ qs.prod := by
  have t := Finset.prod_dvd_prod_of_subset s Finset.univ (primeAt qs len) (Finset.subset_univ s)
  rw [product_all] at t
  exact t

variable (cert : PrimeList qs)
include cert

theorem prime_mem (r : ℕ) (mem : r ∈ qs) : r.Prime :=
  Nat.prime_def.mpr (cert.2 r mem).1

theorem prime_at (len : qs.length = n) (i : Fin n) : (primeAt qs len i).Prime :=
  prime_mem cert _ (List.get_mem _ _)

theorem odd_at (len : qs.length = n) (i : Fin n) : primeAt qs len i % 2 = 1 :=
  (cert.2 _ (List.get_mem _ _)).2

theorem unique_at (len : qs.length = n) : Function.Injective (primeAt qs len) := by
  subst n
  exact List.nodup_iff_injective_get.mp cert.1

theorem product_pos : 0 < qs.prod :=
  Nat.pos_of_ne_zero (List.prod_ne_zero (fun h => (prime_mem cert 0 h).ne_zero rfl))

theorem modulus_formula : modulus qs + 1 = 4*qs.prod := by
  have := product_pos cert
  rw [modulus,← List.prod_eq_foldl]
  omega

theorem divides_order (len : qs.length = n) (i : Fin n) :
    primeAt qs len i ∣ modulus qs + 1 := by
  rw [modulus_formula cert,← product_all len]
  exact dvd_mul_of_dvd_right (Finset.dvd_prod_of_mem _ (Finset.mem_univ _)) _

theorem coprime_to_modulus (len : qs.length = n) (i : Fin n) :
    (primeAt qs len i).Coprime (modulus qs) := by
  have prime := prime_at cert len i
  apply prime.coprime_iff_not_dvd.mpr
  intro h
  have d := Nat.dvd_sub (divides_order cert len i) h
  rw [Nat.add_sub_cancel_left] at d
  exact prime.ne_one (Nat.eq_one_of_dvd_one d)

theorem squarefree_all : Squarefree qs.prod := by
  have perm := Nat.primeFactorsList_unique (rfl : qs.prod = qs.prod) (prime_mem cert)
  exact (Nat.squarefree_iff_nodup_primeFactorsList (ne_of_gt (product_pos cert))).mpr
    (perm.nodup cert.1)

theorem selected_squarefree (len : qs.length = n) (s : Finset (Fin n)) :
    Squarefree (∏ i ∈ s, primeAt qs len i) :=
  (squarefree_all cert).squarefree_of_dvd (divisor len s)

theorem selected_small (len : qs.length = n) (s : Finset (Fin n)) :
    (∏ i ∈ s, primeAt qs len i) < modulus qs := by
  have le := Nat.le_of_dvd (product_pos cert) (divisor len s)
  have := modulus_formula cert
  have := product_pos cert
  omega

theorem selected_large (len : qs.length = n) {s : Finset (Fin n)} (mem : s.Nonempty) :
    1 < ∏ i ∈ s, primeAt qs len i := by
  have pos : 0 < ∏ i ∈ s, primeAt qs len i := Nat.pos_of_ne_zero
    (Finset.prod_ne_zero_iff.mpr (fun i _ => (prime_at cert len i).ne_zero))
  obtain ⟨i,hi⟩ := mem
  exact lt_of_lt_of_le (prime_at cert len i).one_lt
    (Nat.le_of_dvd pos (Finset.dvd_prod_of_mem _ hi))

theorem selected_not_square (len : qs.length = n) {s : Finset (Fin n)}
    (mem : s.Nonempty) (k : ℕ) : (∏ i ∈ s, primeAt qs len i) ≠ k*k := by
  intro eq
  have unit := selected_squarefree cert len s k (dvd_of_eq eq.symm)
  have one := Nat.isUnit_iff.mp unit
  have gt := selected_large cert len mem
  rw [eq,one,Nat.one_mul] at gt
  exact (Nat.lt_irrefl _ gt)

#print axioms product_all
#print axioms divisor
#print axioms prime_mem
#print axioms prime_at
#print axioms odd_at
#print axioms unique_at
#print axioms product_pos
#print axioms modulus_formula
#print axioms divides_order
#print axioms coprime_to_modulus
#print axioms squarefree_all
#print axioms selected_squarefree
#print axioms selected_small
#print axioms selected_large
#print axioms selected_not_square
end Chord.Listed
