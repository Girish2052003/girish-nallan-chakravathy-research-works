import Collector
import Mathlib.GroupTheory.Perm.Cycle.Type

namespace Chord.Validation
open Chord.Certificates

/-- Distinct odd prime degrees remain coprime to the full opposite
    cofactor, including the initial multiplication by four. -/
theorem coprime_omission {qs : List ℕ} {q : ℕ}
    (pr : PrimeList qs) (mem : q ∈ qs) :
    Nat.Coprime q (4*(qs.erase q).prod) := by
  have pq := Nat.prime_def.mpr (pr.2 q mem).1
  have odd := (pr.2 q mem).2
  have two : Nat.Coprime q 2 := (Nat.coprime_primes pq Nat.prime_two).mpr (by omega)
  have four : Nat.Coprime q 4 := two.mul_right two
  have fresh := (List.nodup_cons.mp ((List.perm_cons_erase mem).nodup pr.1)).1
  exact four.mul_right (coprime_rest _ pq fresh
    (fun l h => Nat.prime_def.mpr (pr.2 l (List.mem_of_mem_erase h)).1))

/-- If the group has the target order, every listed prime admits some
    point and a valid abstract collector path. This is existential. -/
theorem witness_exists (G : Type) [AddGroup G] [Fintype G]
    {p q : ℕ} {qs : List ℕ} (factors : PrimeList qs)
    (shape : 4*qs.prod = p+1) (card : Fintype.card G = p+1)
    (mem : q ∈ qs) : Selected G p qs q := by
  haveI : Fact q.Prime := ⟨Nat.prime_def.mpr (factors.2 q mem).1⟩
  have dv : q ∣ Fintype.card G := by
    rw [card,←shape]
    exact dvd_mul_of_dvd_right (List.dvd_prod mem) 4
  obtain ⟨x,hx⟩ := exists_prime_addOrderOf_dvd_card q dv
  have killed : (p+1) • x = 0 := by rw [←card]; exact card_nsmul_eq_zero
  have nz : (qs.erase q).prod • (4 * ([] : List ℕ).prod) • x ≠ 0 := by
    rw [←mul_nsmul,List.prod_nil,mul_one]
    intro zero
    have d := addOrderOf_dvd_iff_nsmul_eq_zero.mpr zero
    rw [hx] at d
    exact (Fact.out (p := q.Prime)).coprime_iff_not_dvd.mp (coprime_omission factors mem) d
  refine ⟨[],[q] ++ qs.erase q,x,_,?_,killed,Route.left (Route.leaf q _),nz⟩
  simpa using (List.perm_cons_erase mem).symm

/-- Mathematical order equivalence for an abstract certificate. The
    existential direction does not depend on enumerating affine x. -/
theorem certificate_iff (G T : Type) [AddGroup G] [AddGroup T] [Fintype G] [Fintype T]
    {qs : List ℕ} {p : ℕ} (pr : PrimeList qs)
    (shape : 4*qs.prod = p+1) (cap : 4*p < qs.prod*qs.prod)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p) :
    (∃ (seen : List ℕ), seen.Nodup ∧ seen ⊆ qs ∧ 4*p < seen.prod*seen.prod ∧
      ∀ q ∈ seen, Selected G p qs q ∨ Selected T p qs q) ↔
      (Fintype.card G = p+1 ∧ Fintype.card T = p+1) := by
  constructor
  · rintro ⟨seen,distinct,sub,hb,h⟩
    exact valid_order pr distinct sub
      (fun l hl => (h l hl).imp (selected_leaf shape) (selected_leaf shape)) sum hasse hb
  · rintro ⟨card,_⟩
    exact ⟨qs,pr.1,fun _ h => h,cap,fun _ h => Or.inl (witness_exists G pr shape card h)⟩

#print axioms coprime_omission
#print axioms witness_exists
#print axioms certificate_iff
end Chord.Validation
