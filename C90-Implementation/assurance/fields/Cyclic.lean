import Certificates

namespace Chord.Cyclic
open Chord.Certificates

theorem divisor {m : Nat} (large : 1 < m) : ∃ p, Prime p ∧ p ∣ m := by
  induction m using Nat.strongRecOn with
  | ind m ih =>
    by_cases h : Prime m
    · exact ⟨m,h,Nat.dvd_refl _⟩
    apply Classical.byContradiction
    intro no
    apply h
    refine ⟨large,?_⟩
    intro d dvd
    by_cases e : d = 1
    · exact Or.inl e
    by_cases f : d = m
    · exact Or.inr f
    have le := Nat.le_of_dvd (by omega : 0 < m) dvd
    have pos : 0 < d := Nat.pos_of_dvd_of_pos dvd (by omega)
    obtain ⟨p,hp,pd⟩ := ih d (by omega) (by omega)
    exact (no ⟨p,hp,Nat.dvd_trans pd dvd⟩).elim

theorem prime_mul {p x y : Nat} (hp : Prime p) (dv : p ∣ x*y) : p ∣ x ∨ p ∣ y := by
  have g : Nat.gcd p x = 1 ∨ Nat.gcd p x = p := hp.2 _ (Nat.gcd_dvd_left p x)
  rcases g with h|h
  · right
    have a := Nat.dvd_gcd (Nat.dvd_mul_right p y) dv
    rw [Nat.gcd_mul_right,h,Nat.one_mul] at a
    exact a
  · left
    exact (Nat.gcd_eq_left_iff_dvd.mp h)

theorem count (n k : Nat) (f : Nat → Nat) (bound : ∀ i, i < k → f i < n)
    (inj : ∀ i j, i < k → j < k → f i = f j → i = j) : k ≤ n := by
  induction n generalizing f k with
  | zero =>
    by_cases h : k = 0
    · omega
    · have := bound 0 (by omega)
      omega
  | succ n ih =>
    cases k with
    | zero => omega
    | succ k =>
      let g := fun i => if f i = n then f k else f i
      have avoid (i) (hi : i < k) : f i ≠ f k := by
        intro e
        have := inj i k (by omega) (by omega) e
        omega
      refine Nat.succ_le_succ (ih k g ?_ ?_)
      · intro i hi
        have := bound k (by omega)
        have := bound i (by omega)
        have := avoid _ hi
        unfold g
        split <;> omega
      · intro i j hi hj eq
        have := avoid _ hi
        have := avoid _ hj
        apply inj i j (by omega) (by omega)
        unfold g at eq
        split at eq <;> split at eq <;> omega

structure Law (A : Type) where
  e : A
  mul : A → A → A
  lhs : ∀ a, mul e a = a
  rhs : ∀ a, mul a e = a
  assoc : ∀ a b c, mul (mul a b) c = mul a (mul b c)

variable {A : Type} (L : Law A)

def pow (x : A) : Nat → A
  | 0 => L.e
  | n+1 => L.mul (pow x n) x

theorem pow_add (x : A) (m n : Nat) : pow L x (m+n) = L.mul (pow L x m) (pow L x n) := by
  induction n with
  | zero => exact (L.rhs _).symm
  | succ n ih => rw [Nat.add_succ,pow,ih,pow,L.assoc]

theorem pow_mul (x : A) (m n : Nat) : pow L x (m*n) = pow L (pow L x m) n := by
  induction n with
  | zero => rw [Nat.mul_zero,pow,pow]
  | succ n ih => rw [Nat.mul_succ,pow_add,ih,pow]

theorem pow_period (x : A) (n k : Nat) (h : pow L x n = L.e) : pow L x (n*k) = L.e := by
  induction k with
  | zero => rw [Nat.mul_zero,pow]
  | succ k ih => rw [Nat.mul_succ,pow_add,ih,h,L.lhs]

theorem least {P : Nat → Prop} (n : Nat) (a : P n) :
    ∃ i, P i ∧ ∀ j, j < i → ¬P j := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    by_cases t : ∃ j, j < n ∧ P j
    · obtain ⟨j,h,g⟩ := t
      exact ih j h g
    · exact ⟨n,a,fun j h g => t ⟨j,h,g⟩⟩

theorem exact_order (x : A) (m : Nat) (pos : 0 < m) (unit : pow L x m = L.e)
    (checks : ∀ q, Prime q → q ∣ m → pow L x (m/q) ≠ L.e)
    (j : Nat) (hj : 0 < j) (hj' : j < m) : pow L x j ≠ L.e := by
  intro small
  obtain ⟨d,⟨d0,hd⟩,minimal⟩ := least (P := fun i => 0 < i ∧ pow L x i = L.e) j ⟨hj,small⟩
  have dm : d < m := by
    by_cases h : j < d
    · exact (minimal j h ⟨hj,small⟩).elim
    · omega
  have rem : pow L x (m%d) = L.e := by
    have eq := pow_add L x (d*(m/d)) (m%d)
    rw [Nat.div_add_mod,unit,pow_period L x _ _ hd,L.lhs] at eq
    exact eq.symm
  have dvd : d ∣ m := by
    apply Nat.dvd_iff_mod_eq_zero.mpr
    by_cases h : m%d = 0
    · exact h
    · exact (minimal _ (Nat.mod_lt _ d0) ⟨by omega,rem⟩).elim
  obtain ⟨k,hk⟩ := dvd
  have kk : 1 < k := by
    cases k with
    | zero => rw [Nat.mul_zero] at hk; omega
    | succ k =>
      cases k with
      | zero => rw [Nat.mul_one] at hk; omega
      | succ k => omega
  obtain ⟨q,hq,dq⟩ := divisor kk
  apply checks q hq (by rw [hk]; exact Nat.dvd_trans dq (Nat.dvd_mul_left _ _))
  rw [hk,Nat.mul_div_assoc d dq]
  exact pow_period L x d _ hd

theorem distinct (x : A) (m : Nat) (pos : 0 < m) (unit : pow L x m = L.e)
    (checks : ∀ q, Prime q → q ∣ m → pow L x (m/q) ≠ L.e)
    (i j : Nat) (hi : i < m) (hj : j < m) (eq : pow L x i = pow L x j) : i = j := by
  have ordered (s t : Nat) (lt : s < t) (b : t < m) (e : pow L x s = pow L x t) : False := by
    apply exact_order L x m pos unit checks (t-s) (by omega) (by omega)
    have r := congrArg (L.mul (pow L x (m-s))) e
    rw [← pow_add,← pow_add,show m-s+s=m by omega,show m-s+t=m+(t-s) by omega,
      pow_add L x m (t-s),unit,L.lhs] at r
    exact r.symm
  by_cases lt : i < j
  · exact (ordered i j lt hj eq).elim
  by_cases gt : j < i
  · exact (ordered j i gt hi eq.symm).elim
  omega
end Chord.Cyclic
