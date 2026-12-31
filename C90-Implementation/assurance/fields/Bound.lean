import Plane

/-! A norm-one pair has at most two second coordinates for each first
    coordinate. We bound the order by 2p, without requiring p ≡ 3 mod 4. -/
namespace Chord.Plane
open Chord.Cyclic Chord.Certificates

variable {p : Nat}

theorem diff_of_mod {a b : Nat} (eq : a%p = b%p) : p ∣ a-b := by
  have t := Nat.mod_add_div a p
  have s := Nat.mod_add_div b p
  rw [eq] at t
  have aux : a-b = (b%p+p*(a/p)) - (b%p+p*(b/p)) := (congrArg (· - b) t.symm).trans (congrArg (fun w => (b%p+p*(a/p))-w) s.symm)
  rw [aux]
  rw [Nat.add_sub_add_left]
  exact Nat.dvd_sub (Nat.dvd_mul_right _ _) (Nat.dvd_mul_right _ _)

theorem square_split (hp : Prime p) {a b : Nat} (_ba : b ≤ a) (eq : a*a%p = b*b%p) :
    p ∣ a-b ∨ p ∣ a+b := by
  have q : (a-b)*(a+b) = a*a-b*b := by
    rw [Nat.sub_mul,Nat.mul_add,Nat.mul_add,Nat.mul_comm b a,Nat.add_comm (a*a),
      Nat.add_sub_add_left]
  exact prime_mul hp (by rw [q]; exact diff_of_mod eq)

theorem split_values (hp : Prime p) {a b : Nat} (ap : a < p) (bp : b < p)
    (eq : a*a%p = b*b%p) (sign : (2*a < p ↔ 2*b < p)) : a = b := by
  have ordered {x y : Nat} (xp : x < p) (yp : y < p) (yx : y ≤ x)
      (sq : x*x%p = y*y%p) (s : (2*x < p ↔ 2*y < p)) : x = y := by
    rcases square_split hp yx sq with e|e
    · have h := Nat.dvd_iff_mod_eq_zero.mp e
      rw [Nat.mod_eq_of_lt (by omega : x-y < p)] at h
      omega
    · have h := Nat.dvd_iff_mod_eq_zero.mp e
      by_cases small : x+y < p
      · rw [Nat.mod_eq_of_lt small] at h
        omega
      · rw [Nat.mod_eq_sub_mod (by omega : x+y ≥ p),Nat.mod_eq_of_lt (by omega : x+y-p < p)] at h
        omega
  rcases Nat.le_total b a with h|h
  · exact ordered ap bp h eq sign
  · exact (ordered bp ap h eq.symm sign.symm).symm

theorem cancel {x a b : Fin p} (eq : x + a = x + b) : a = b := by
  have ha := a.isLt
  have hb := b.isLt
  have hx := x.isLt
  have aux (k : Fin p) (hk : k.val < p) :
      ((p - x.val) + (x.val + k.val)%p)%p = k.val := by
    rw [Nat.add_mod_mod,← Nat.add_assoc, Nat.sub_add_cancel (Nat.le_of_lt hx),
      Nat.add_mod_left, Nat.mod_eq_of_lt hk]
  have z := congrArg Fin.val eq
  rw [Fin.val_add,Fin.val_add] at z
  apply Fin.ext
  exact (aux a ha).symm.trans ((congrArg (fun u => (p-x.val+u)%p) z).trans (aux b hb))

def label (z : V p) : Nat := z.1.val + if 2*z.2.val < p then 0 else p

theorem label_lt (z : V p) : label z < 2*p := by
  have := z.1.isLt
  unfold label
  split <;> omega

variable [NeZero p]

theorem same (hp : Prime p) {c : Fin p} (hc : c*c = red p 1) {u v : V p}
    (hu : onCircle c u) (hv : onCircle c v) (eq : label u = label v) : u = v := by
  have := u.1.isLt
  have := v.1.isLt
  unfold label at eq
  have a : u.1 = v.1 := by
    apply Fin.ext
    split at eq <;> split at eq <;> omega
  have b : 2*u.2.val < p ↔ 2*v.2.val < p := by
    split at eq <;> split at eq <;> omega
  have e := (norm hc hu).trans (norm hc hv).symm
  rw [a] at e
  have r := congrArg Fin.val (cancel e)
  rw [Fin.val_mul,Fin.val_mul] at r
  exact Prod.ext a (Fin.ext (split_values hp u.2.isLt v.2.isLt r b))

theorem order_bound (hp : Prime p) {c : Fin p} (hc : c*c = red p 1) {x : V p}
    (hx : onCircle c x) (m : Nat) (pos : 0 < m) (unit : pow (law c) x m = (law c).e)
    (checks : ∀ q, Prime q → q ∣ m → pow (law c) x (m/q) ≠ (law c).e) : m ≤ 2*p := by
  refine count (2*p) m (fun i => label (pow (law c) x i)) (fun _ _ => label_lt _) ?_
  intro i j hi hj eq
  apply distinct (law c) x m pos unit checks i j hi hj
  exact same hp hc (pow_circle hc hx _) (pow_circle hc hx _) eq

end Chord.Plane
