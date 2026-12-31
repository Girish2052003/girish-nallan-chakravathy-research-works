import Exponent
import Bound

/-! Elementary positive-residue permutation proof of Fermat's identity.
    Uses the Prime predicate and prime-divisor lemma already used to
    certify the three fields. No external number-theory oracle is used. -/
namespace Chord.C90.Limbs
open Chord.Certificates

def units (p : Nat) := List.range' 1 (p-1)
def times (p a x : Nat) := a*x%p

def prod : List Nat → Nat
 | [] => 1
 | x::xs => x*prod xs

variable {p a x y : Nat} {xs ys : List Nat}

theorem mem_units : x ∈ units p ↔ 0 < x ∧ x < p := by
  simp only [units, List.mem_range', Nat.one_mul]
  constructor
  · rintro ⟨i, hi, h⟩
    omega
  · intro h
    exact ⟨x-1, by omega, by omega⟩

theorem nonzero_mul (hp : Prime p) (ha : a%p ≠ 0) (hx : x%p ≠ 0) :
    (a*x)%p ≠ 0 := by
  intro eq
  rcases Chord.Cyclic.prime_mul hp (Nat.dvd_iff_mod_eq_zero.mpr eq) with h | h
  · exact ha (Nat.dvd_iff_mod_eq_zero.mp h)
  · exact hx (Nat.dvd_iff_mod_eq_zero.mp h)

theorem ordered_cancel (hp : Prime p) (ha : a%p ≠ 0) (hx : x<p)
    (eq : (a*x)%p = (a*y)%p) : x ≤ y := by
  have dv := Chord.Plane.diff_of_mod eq
  rw [← Nat.mul_sub] at dv
  rcases Chord.Cyclic.prime_mul hp dv with h | h
  · exact False.elim (ha (Nat.dvd_iff_mod_eq_zero.mp h))
  · have h0 := Nat.dvd_iff_mod_eq_zero.mp h
    rw [Nat.mod_eq_of_lt (by omega : x-y < p)] at h0
    omega

theorem residue_cancel (hp : Prime p) (ha : a%p ≠ 0) (hx : x<p) (hy : y<p)
    (eq : (a*x)%p = (a*y)%p) : x = y :=
  Nat.le_antisymm (ordered_cancel hp ha hx eq) (ordered_cancel hp ha hy eq.symm)

theorem permute_list (nd : xs.Nodup) (len : xs.length=ys.length)
    (inside : ∀ z ∈ xs, z ∈ ys) : xs.Perm ys := by
  induction xs generalizing ys with
  | nil =>
    have zero := List.eq_nil_of_length_eq_zero (show ys.length=0 by simpa using len.symm)
    rw [zero]
  | cons x xs ih =>
    obtain ⟨before, after, shape⟩ := List.append_of_mem (inside x (by simp))
    subst ys
    have d := List.nodup_cons.mp nd
    have sub : ∀ z ∈ xs, z ∈ before ++ after := by
      intro z hz
      have neq : z ≠ x := by intro e; exact d.1 (e ▸ hz)
      have found := inside z (by simp [hz])
      simpa [neq] using found
    have l : xs.length = (before ++ after).length := by
      simp only [List.length_append, List.length_cons] at len ⊢
      omega
    exact (List.Perm.cons x (ih d.2 l sub)).trans List.perm_middle.symm

theorem permute_units (hp : Prime p) (ha : a%p ≠ 0) :
    ((units p).map (times p a)).Perm (units p) := by
  apply permute_list
  · unfold List.Nodup
    apply List.pairwise_map.mpr
    apply List.Pairwise.imp_of_mem _ (show (units p).Nodup from List.nodup_range')
    intro x y hx hy neq eq
    exact neq (residue_cancel hp ha (mem_units.mp hx).2 (mem_units.mp hy).2 eq)
  · simp
  · intro z hz
    obtain ⟨x,hx,rfl⟩ := List.mem_map.mp hz
    have bounds := mem_units.mp hx
    have nz : x%p ≠ 0 := by rw [Nat.mod_eq_of_lt bounds.2]; omega
    exact mem_units.mpr ⟨Nat.pos_of_ne_zero (nonzero_mul hp ha nz), Nat.mod_lt _ (by omega)⟩

theorem prod_perm (eq : xs.Perm ys) : prod xs = prod ys := by
  induction eq with
  | nil => rfl
  | cons _ _ ih => simp only [prod, ih]
  | swap x y xs => simp only [prod]; exact Nat.mul_left_comm _ _ _
  | trans _ _ left right => exact left.trans right

theorem prod_nonzero (hp : Prime p) (h : ∀ x ∈ xs, 0<x ∧ x<p) : prod xs % p ≠ 0 := by
  induction xs with
  | nil =>
    have := hp.1
    rw [prod, Nat.mod_eq_of_lt (by omega : 1<p)]
    decide
  | cons x xs ih =>
    simp only [List.forall_mem_cons] at h
    rw [prod]
    apply nonzero_mul hp _ (ih h.2)
    rw [Nat.mod_eq_of_lt h.1.2]
    omega

theorem prod_times (p a : Nat) (xs : List Nat) :
    prod (xs.map (times p a)) % p = a^xs.length * prod xs % p := by
  induction xs with
  | nil => simp [prod]
  | cons x xs ih =>
    rw [List.map_cons, prod, List.length_cons, Nat.pow_succ, prod, times, Nat.mod_mul_mod,
        ← Nat.mul_mod_mod, ih, Nat.mul_mod_mod]
    congr 1
    ac_rfl

theorem fermat (hp : Prime p) (ha : a%p ≠ 0) : a^(p-1)%p = 1 := by
  have p2 := hp.1
  have nz := prod_nonzero hp (xs:=units p) (fun _ hz => mem_units.mp hz)
  have length : (units p).length = p-1 := List.length_range'
  have eq := prod_times p a (units p)
  rw [prod_perm (permute_units hp ha), length] at eq
  apply residue_cancel hp nz (Nat.mod_lt _ (by omega)) (by omega)
  rw [Nat.mul_mod_mod, Nat.mul_comm, Nat.mul_one]
  exact eq.symm

#print axioms mem_units
#print axioms nonzero_mul
#print axioms ordered_cancel
#print axioms residue_cancel
#print axioms permute_list
#print axioms permute_units
#print axioms prod_perm
#print axioms prod_nonzero
#print axioms prod_times
#print axioms fermat
end Chord.C90.Limbs
