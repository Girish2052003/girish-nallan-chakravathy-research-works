import Coverage

namespace Chord.Validation
open Chord.Certificates

/-- Sufficient geometric facts for a list of representatives. The
    exceptional abscissae contain only points killed by four. For every
    other abscissa at least one of the two signs is represented. -/
structure Enumeration (G : Type) [AddCommGroup G] (p : ℕ) (xs : List G) where
  coord : G → ℕ
  range : ∀ x, coord x < p
  exceptional : ∀ x, coord x < 2 → (4:ℕ) • x = 0
  enumerated : ∀ x, 2 ≤ coord x → coord x < p → x ∈ xs ∨ -x ∈ xs

variable {G : Type} [AddCommGroup G] [Fintype G]
    {p q : ℕ} {qs : List ℕ} {xs : List G}

/-- One of the enumerated representatives detects the prime. -/
theorem hit (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (card : Fintype.card G = p+1) (e : Enumeration G p xs) (hq : q ∈ qs) :
    ∃ x ∈ xs, (4*(qs.erase q).prod) • x ≠ 0 := by
  haveI : Fact q.Prime := ⟨Nat.prime_def.mpr (pr.2 q hq).1⟩
  have hd : q ∣ Fintype.card G := by
    rw [card,←shape]
    exact dvd_mul_of_dvd_right (List.dvd_prod hq) 4
  obtain ⟨x,hx⟩ := exists_prime_addOrderOf_dvd_card q hd
  have nz : (4*(qs.erase q).prod) • x ≠ 0 := by
    intro h
    have d := addOrderOf_dvd_iff_nsmul_eq_zero.mpr h
    rw [hx] at d
    exact (Fact.out (p := q.Prime)).coprime_iff_not_dvd.mp (coprime_omission pr hq) d
  have lo : 2 ≤ e.coord x := by
    by_contra h
    apply nz
    rw [mul_nsmul,e.exceptional x (by omega),smul_zero]
  rcases e.enumerated x lo (e.range x) with mem|mem
  · exact ⟨x,mem,nz⟩
  · exact ⟨-x,mem,by rw [smul_neg]; exact neg_ne_zero.mpr nz⟩

variable [DecidableEq G]

theorem complete_scan (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (card : Fintype.card G = p+1) (e : Enumeration G p xs) (s : ℕ → Bool) :
    covered qs (scan qs s xs) = qs := by
  unfold covered
  apply List.filter_eq_self.mpr
  intro l hl
  exact (scan_exact pr.1 _ _ _).mpr (Or.inr ⟨hl,hit pr shape card e hl⟩)

theorem exceeds (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (cap : 4*p < qs.prod * qs.prod) (card : Fintype.card G = p+1)
    (e : Enumeration G p xs) (s : ℕ → Bool) :
    4*p < (covered qs (scan qs s xs)).prod ^ 2 := by
  rw [complete_scan pr shape card e,pow_two]
  exact cap

#print axioms hit
#print axioms complete_scan
#print axioms exceeds
end Chord.Validation
