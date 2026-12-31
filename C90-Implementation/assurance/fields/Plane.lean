import Cyclic
import OrderCheck

namespace Chord.Plane
open Chord.Cyclic Chord.Certificates Chord.OrderCheck

variable {p : Nat} [NeZero p]
abbrev V (p : Nat) := Fin p × Fin p
def red (p : Nat) [NeZero p] (x : Nat) : Fin p := ⟨x%p,Nat.mod_lt _ (Nat.pos_of_ne_zero (NeZero.ne p))⟩
def point (p : Nat) [NeZero p] (z : Raw) : V p := (red p z.1,red p z.2)
def prod (c : Fin p) (x y : V p) : V p :=
  (x.1*y.1 + c*(x.2*y.2), x.1*y.2+x.2*y.1)

theorem red_add (a b : Nat) : red p (a+b) = red p a + red p b := by
  apply Fin.ext
  exact Nat.add_mod _ _ _

theorem red_is_mul (a b : Nat) : red p (a*b) = red p a * red p b := by
  apply Fin.ext
  exact Nat.mul_mod _ _ _

theorem red_mod {n : Nat} (dv : p ∣ n) (x : Nat) : red p (x%n) = red p x :=
  Fin.ext (Nat.mod_mod_of_dvd _ dv)

theorem reduce_times {n : Nat} (dv : p ∣ n) (z v : Raw) :
    point p (times n z v) = prod (red p (n-1)) (point p z) (point p v) := by
  simp only [point,times,prod,red_mod dv,red_add,red_is_mul]

section
omit [NeZero p]
private theorem addc (a b : Fin p) : a+b=b+a := by
  apply Fin.ext
  simp only [Fin.val_add,Nat.add_comm]
private theorem adda (a b c : Fin p) : a+b+c=a+(b+c) := by
  apply Fin.ext
  simp only [Fin.val_add,Nat.mod_add_mod,Nat.add_mod_mod,Nat.add_assoc]

private theorem left (a b c : Fin p) : a*(b+c) = a*b+a*c := by
  apply Fin.ext
  simp only [Fin.val_add,Fin.val_mul,Nat.mul_mod_mod,Nat.mod_add_mod,Nat.add_mod_mod,
    Nat.mul_add]

private theorem right (a b c : Fin p) : (a+b)*c = a*c+b*c := by
  rw [Fin.mul_comm,left,Fin.mul_comm c,Fin.mul_comm c]

end

local instance : Std.Associative (α := Fin p) (· + ·) := ⟨adda⟩
local instance : Std.Commutative (α := Fin p) (· + ·) := ⟨addc⟩
local instance : Std.Associative (α := Fin p) (· * ·) := ⟨Fin.mul_assoc⟩
local instance : Std.Commutative (α := Fin p) (· * ·) := ⟨Fin.mul_comm⟩

omit [NeZero p] in
theorem assoc (c : Fin p) (a b d : V p) :
    prod c (prod c a b) d = prod c a (prod c b d) := by
  apply Prod.ext <;> simp only [prod,left,right] <;> ac_rfl

theorem mul_z (x : Fin p) : x * red p 0 = red p 0 := by
  apply Fin.ext
  simp only [Fin.val_mul,red,Nat.zero_mod,Nat.mul_zero]

theorem add_z (x : Fin p) : x + red p 0 = x := by
  apply Fin.ext
  simp only [Fin.val_add,red,Nat.zero_mod,Nat.add_zero,Nat.mod_eq_of_lt x.isLt]

theorem mul_o (x : Fin p) : x * red p 1 = x := by
  apply Fin.ext
  simp only [Fin.val_mul,red,Nat.mul_mod_mod,Nat.mul_one,Nat.mod_eq_of_lt x.isLt]

theorem prod_r (c : Fin p) (x : V p) : prod c x (point p (1,0)) = x := by
  simp only [prod,point,mul_o,mul_z,add_z,addc (red p 0)]

omit [NeZero p] in
theorem prod_c (c : Fin p) (x y : V p) : prod c x y = prod c y x := by
  apply Prod.ext <;> simp only [prod] <;> ac_rfl

def law (c : Fin p) : Law (V p) where
  e := point p (1,0)
  mul := prod c
  lhs := fun x => (prod_c _ _ _).trans (prod_r c x)
  rhs := prod_r c
  assoc := assoc c

def bar (c : Fin p) (x : V p) : V p := (x.1,c*x.2)

theorem bar_mul {c : Fin p} (hc : c*c = red p 1) (x y : V p) :
    bar c (prod c x y) = prod c (bar c x) (bar c y) := by
  apply Prod.ext <;> simp only [bar,prod,left]
  · have u : c*x.2*(c*y.2) = x.2*y.2 := by
      rw [show c*x.2*(c*y.2) = (x.2*y.2)*(c*c) by ac_rfl,hc,mul_o]
    rw [u]
  · ac_rfl

def onCircle (c : Fin p) (x : V p) := prod c x (bar c x) = point p (1,0)

theorem closed {c : Fin p} (hc : c*c = red p 1)
    {x y : V p} (hx : onCircle c x) (hy : onCircle c y) : onCircle c (prod c x y) := by
  unfold onCircle at *
  rw [bar_mul hc,assoc,← assoc c y,prod_c c y (bar c x),assoc c (bar c x),hy,prod_r,hx]

theorem pow_circle {c : Fin p} (hc : c*c = red p 1) {x : V p}
    (hx : onCircle c x) (i : Nat) : onCircle c (pow (law c) x i) := by
  induction i with
  | zero =>
    change prod c (point p (1,0)) (bar c (point p (1,0))) = point p (1,0)
    rw [prod_c,prod_r]
    simp only [bar,point,mul_z]
  | succ i ih => exact closed hc ih hx

theorem norm {c : Fin p} (hc : c*c = red p 1) {x : V p} (hx : onCircle c x) :
    x.1*x.1 + x.2*x.2 = red p 1 := by
  have t := congrArg Prod.fst hx
  simp only [prod,bar,point] at t
  rw [show c*(x.2*(c*x.2)) = (x.2*x.2)*(c*c) by ac_rfl,hc,mul_o] at t
  exact t

end Chord.Plane
