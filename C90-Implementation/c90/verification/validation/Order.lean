import Certificates
import Mathlib.GroupTheory.OrderOfElement
import Mathlib.Data.Nat.Prime.Basic

/- A conditional soundness theorem for the public order test.
   No fact about a particular curve is assumed through a new axiom. -/
namespace Chord.Validation
open Chord.Certificates

/-- An abstract witness at a successful leaf. The cofactor represents the
    cofactor already applied to the original point. -/
def Leaf (G : Type) [AddGroup G] (p q : ℕ) :=
  ∃ (x : G) (cofactor : ℕ), cofactor*q = p+1 ∧ (p+1) • x = 0 ∧ cofactor • x ≠ 0

def Gap (a b : ℕ) := (a-b)+(b-a)

theorem gap_zero (a b : ℕ) : Gap a b = 0 ↔ a=b := by unfold Gap; omega

theorem leaf_order {G : Type} [AddGroup G] [Fintype G] {p q : ℕ}
    (prime : Nat.Prime q) (w : Leaf G p q) : q ∣ Fintype.card G ∧ q ∣ p+1 := by
  obtain ⟨x,b,hb,hx,nz⟩ := w
  haveI : Fact q.Prime := ⟨prime⟩
  have killed : q • (b • x) = 0 := by rw [← mul_nsmul,hb]; exact hx
  have eq : addOrderOf (b • x) = q := addOrderOf_eq_prime killed nz
  exact ⟨eq ▸ (addOrderOf_dvd_card (x := b • x)),⟨b,by rw [←hb,Nat.mul_comm]⟩⟩

/-- A node of the divide-and-conquer collector. Children inherit the
    target order after multiplication by the opposite half-product. -/
def Node (G : Type) [AddGroup G] (p cofactor : ℕ) (qs : List ℕ) (x y : G) :=
  cofactor*qs.prod = p+1 ∧ y = cofactor • x ∧ (p+1) • x = 0

variable {G T : Type} [AddGroup G] [AddGroup T]
variable {p cofactor : ℕ} {x y : G}
theorem children {left right : List ℕ}
    (parent : Node G p cofactor (left ++ right) x y) :
    Node G p (cofactor*left.prod) right x (left.prod • y) ∧
    Node G p (cofactor*right.prod) left x (right.prod • y) := by
  rcases parent with ⟨h,rfl,hx⟩
  rw [List.prod_append] at h
  exact ⟨⟨by rw [Nat.mul_assoc]; exact h,by rw [mul_nsmul],hx⟩,
         ⟨by rw [Nat.mul_assoc,Nat.mul_comm right.prod]; exact h,by rw [mul_nsmul],hx⟩⟩

theorem root_node {seen unseen : List ℕ}
    (shape : 4 * (seen.prod*unseen.prod) = p+1) (killed : (p+1) • x = 0) :
    Node G p (4*seen.prod) unseen x ((4*seen.prod) • x) :=
  ⟨by rw [Nat.mul_assoc]; exact shape,rfl,killed⟩

theorem singleton {q : ℕ} (node : Node G p cofactor [q] x y) (nz : y ≠ 0) :
    Leaf G p q := by
  obtain ⟨h,rfl,hx⟩ := node
  exact ⟨x,cofactor,by simpa using h,hx,nz⟩

theorem coprime_rest (qs : List ℕ) {q : ℕ} (prime : q.Prime)
    (fresh : q ∉ qs) (primes : ∀ l ∈ qs, Nat.Prime l) : q.Coprime qs.prod := by
  induction qs with
  | nil => simp
  | cons l ls ih =>
    simp only [List.mem_cons,not_or] at fresh
    rw [List.prod_cons]
    exact ((Nat.coprime_primes prime (primes _ (by simp))).mpr fresh.1).mul_right
      (ih fresh.2 (fun r hr => primes r (by simp [hr])))

theorem distinct_product (qs : List ℕ) (bound : ℕ) (once : qs.Nodup)
    (certs : ∀ l ∈ qs, Nat.Prime l ∧ l ∣ bound) : qs.prod ∣ bound := by
  induction qs with
  | nil => simp
  | cons l ls ih =>
    obtain ⟨fresh,nd⟩ := List.nodup_cons.mp once
    have hc := certs l (by simp)
    have rest : ∀ r ∈ ls, Nat.Prime r ∧ r ∣ bound := fun r hr => certs r (by simp [hr])
    rw [List.prod_cons]
    exact (coprime_rest ls hc.1 fresh (fun r hr => (rest r hr).1)).mul_dvd_of_dvd_of_dvd
      hc.2 (ih nd rest)

variable [Fintype G] [Fintype T]

theorem either_side {q : ℕ} (prime : q.Prime)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (w : Leaf G p q ∨ Leaf T p q) :
    q ∣ Fintype.card G ∧ q ∣ Fintype.card T ∧ q ∣ p+1 := by
  have divsum (h : q ∣ p+1) : q ∣ Fintype.card G + Fintype.card T := by
    rw [sum]
    exact dvd_mul_of_dvd_right h 2
  rcases w with l|r
  · have a := leaf_order prime l
    exact ⟨a.1,(Nat.dvd_add_iff_right a.1).mpr (divsum a.2),a.2⟩
  · have b := leaf_order prime r
    have d := divsum b.2
    rw [Nat.add_comm] at d
    exact ⟨(Nat.dvd_add_iff_right b.1).mpr d,b.1,b.2⟩

theorem force_equal {a b d : ℕ} (da : d ∣ a) (db : d ∣ b)
    (small : Gap a b * Gap a b < d*d) : a=b := by
  have lt : Gap a b < d := by
    by_contra h
    exact (Nat.not_le_of_lt small) (Nat.mul_le_mul (by omega) (by omega))
  exact (gap_zero _ _).mp (Nat.eq_zero_of_dvd_of_lt
    (Nat.dvd_add (Nat.dvd_sub da db) (Nat.dvd_sub db da)) lt)

/-- Soundness of the strict threshold for arbitrary finite additive groups
    with the curve/twist order sum and the Hasse bound. -/
theorem valid_order {degrees seen : List ℕ}
    (factors : PrimeList degrees) (once : seen.Nodup) (subset : seen ⊆ degrees)
    (witnesses : ∀ q ∈ seen, Leaf G p q ∨ Leaf T p q)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p)
    (accepted : 4*p < seen.prod*seen.prod) :
    Fintype.card G = p+1 ∧ Fintype.card T = p+1 := by
  have hp (q) (hq : q ∈ seen) : Nat.Prime q :=
    Nat.prime_def.mpr (factors.2 q (subset hq)).1
  have hdiv (q) (hq : q ∈ seen) := either_side (hp q hq) sum (witnesses q hq)
  have dg := distinct_product seen (Fintype.card G) once
    (fun q hq => ⟨hp q hq,(hdiv q hq).1⟩)
  have dp := distinct_product seen (p+1) once
    (fun q hq => ⟨hp q hq,(hdiv q hq).2.2⟩)
  have eq := force_equal dg dp (lt_of_le_of_lt hasse accepted)
  exact ⟨eq,by omega⟩

/- Each profile has enough available degrees *if all are witnessed*. -/
set_option maxRecDepth 8192 in
set_option maxHeartbeats 1500000 in
theorem capacity :
    4 * modulus factors128 < factors128.prod * factors128.prod ∧
    4 * modulus factors192 < factors192.prod * factors192.prod ∧
    4 * modulus factors256 < factors256.prod * factors256.prod := by decide +kernel

#print axioms gap_zero
#print axioms leaf_order
#print axioms children
#print axioms root_node
#print axioms singleton
#print axioms coprime_rest
#print axioms distinct_product
#print axioms either_side
#print axioms force_equal
#print axioms valid_order
#print axioms capacity
end Chord.Validation
