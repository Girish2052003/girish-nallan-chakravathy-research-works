import Events

namespace Chord.Validation
open Chord.Certificates

/-- Only test a bound after a new successful leaf, then terminate early. -/
def stop (p acc : ℕ) : List ℕ → Bool
  | [] => false
  | q :: qs => if 4*p < (acc*q)^2 then true else stop p (acc*q) qs

theorem stop_iff (p acc : ℕ) (qs : List ℕ) (le : acc^2 ≤ 4*p)
    (pos : ∀ q ∈ qs, 0 < q) :
    stop p acc qs = true ↔ 4*p < (acc*qs.prod)^2 := by
  induction qs generalizing acc with
  | nil => simp [stop,Nat.not_lt.mpr le]
  | cons q qs ih =>
    have tail : ∀ a ∈ qs, 0 < a := fun a h => pos a (List.mem_cons_of_mem q h)
    rw [stop,List.prod_cons,←Nat.mul_assoc]
    split
    next large =>
      have nonzero : qs.prod ≠ 0 :=
        mt List.prod_eq_zero_iff.mp (fun h => (Nat.lt_irrefl 0) (tail 0 h))
      have grow : acc*q ≤ acc*q*qs.prod :=
        Nat.le_mul_of_pos_right _ (Nat.pos_of_ne_zero nonzero)
      exact iff_of_true rfl (lt_of_lt_of_le large (Nat.pow_le_pow_left grow _))
    next small => exact ih _ (Nat.le_of_not_lt small) tail

variable {G T : Type} [AddCommGroup G] [AddCommGroup T] [DecidableEq G] [DecidableEq T]
    {p : ℕ} {qs : List ℕ} {xs : List (G × T)}

/-- In the field loop a failed order test ends the scan before visiting
    any leaves for that abscissa. -/
def prefixOK (p : ℕ) (xs : List (G × T)) : List (G × T) :=
  xs.takeWhile (fun z => decide ((p+1) • z = 0))

def accepts (p : ℕ) (qs : List ℕ) (xs : List (G × T)) : Bool :=
  stop p 1 (events qs (fun _ => false) (prefixOK p xs))

theorem acceptance_test (pr : PrimeList qs) (hp : 0 < p) :
    accepts p qs xs = true ↔ 4*p < (found qs (prefixOK p xs)).prod ^ 2 := by
  have perm := final_perm pr.1 (prefixOK p xs)
  unfold accepts found
  rw [stop_iff _ _ _ (by simp; omega),one_mul,perm.prod_eq]
  intro q hq
  have h := (pr.2 q (List.mem_filter.mp (perm.mem_iff.mp hq)).1).1.1
  omega

theorem killed_prefix (p : ℕ) (xs : List (G × T)) :
    ∀ z ∈ prefixOK p xs, (p+1) • z = 0 := by
  induction xs with
  | nil => simp [prefixOK]
  | cons x xs ih =>
    by_cases h : (p+1) • x = 0
    · simpa [prefixOK,h] using ih
    · simp [prefixOK,h]

variable [Fintype G] [Fintype T]

theorem whole_prefix (cg : Fintype.card G = p+1) (ct : Fintype.card T = p+1)
    (xs : List (G × T)) : prefixOK p xs = xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have g : (p+1) • x.1 = 0 := by rw [←cg]; exact card_nsmul_eq_zero
    have t : (p+1) • x.2 = 0 := by rw [←ct]; exact card_nsmul_eq_zero
    have h : (p+1) • x = 0 := Prod.ext g t
    simpa [prefixOK,h] using ih

theorem order_iff (hp : 0 < p) (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (cap : 4*p < qs.prod*qs.prod)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p)
    (e : Enumeration G p (xs.map Prod.fst)) :
    accepts p qs xs = true ↔
    Fintype.card G = p+1 ∧ Fintype.card T = p+1 := by
  rw [acceptance_test pr hp]
  constructor
  · exact mixed_sound pr shape sum hasse (killed_prefix _ _)
  · rintro ⟨cg,ct⟩
    rw [whole_prefix cg ct,mixed_complete pr shape cg e,pow_two]
    exact cap

#print axioms stop_iff
#print axioms acceptance_test
#print axioms killed_prefix
#print axioms whole_prefix
#print axioms order_iff
end Chord.Validation
