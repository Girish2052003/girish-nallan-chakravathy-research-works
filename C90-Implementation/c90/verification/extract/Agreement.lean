import Chord
import Mathlib.Algebra.Field.ZMod

/- The value formulas here reproduce the operation order in action.c.
   The caller is responsible for word and memory semantics.
   These bridge definitions are reconstructed from the displayed C calls.
-/
namespace Chord.Extracted
variable {h : ℕ}

def start_curve (a : R h) : Pair h :=
  let t0 := a + (2 : R h)
  let t1 := half t0
  let t2 := half t1
  let t3 := (1 : R h)
  (t2, t3)

def finish_curve (n d : R h) (di : R h → R h) : R h :=
  let t0 := di d
  let t1 := t0 * n
  let t2 := t1 + t1
  let t3 := t2 + t2
  let t4 := t3 - (2 : R h)
  t4

theorem start_value (a : R h) :
    4*(start_curve a).1 = (a+2)*(start_curve a).2 := by
  simp only [start_curve, half, mul_one]
  calc
    _ = (a+2) * (2 * ↑(h+1))^2 := by ring
    _ = _ := by rw [inv_two, one_pow, mul_one]

theorem finish_value (a n d : R h) (di : R h → R h)
    (ratio : 4*n = (a+2)*d) (ok : d*di d = 1) :
    finish_curve n d di = a := by
  calc
    _ = 4*n*di d - 2 := by unfold finish_curve; ring
    _ = _ := by rw [ratio, mul_assoc, ok, mul_one, add_sub_cancel_right]

variable {K : Type} [CommRing K]

def twice (x z n d : K) : K × K :=
  let t0 := x + z
  let t1 := x - z
  let t2 := t0 ^ 2
  let t3 := t1 ^ 2
  let t4 := t2 - t3
  let t5 := t3 * d
  let t6 := t2 * t5
  let t7 := t4 * n
  let t8 := t7 + t5
  let t9 := t4 * t8
  (t6, t9)

def differential (x z y w dx dz : K) : K × K :=
  let t0 := x + z
  let t1 := y - w
  let t2 := t0 * t1
  let t3 := x - z
  let t4 := y + w
  let t5 := t3 * t4
  let t6 := t2 + t5
  let t7 := t2 - t5
  let t8 := t6 ^ 2
  let t9 := t7 ^ 2
  let t10 := dz * t8
  let t11 := dx * t9
  (t10, t11)

theorem twice_value (a x z n d : K) (ratio : 4*n = (a+2)*d) :
    twice x z n d = (d*(x^2-z^2)^2, 4*d*x*z*(x^2+a*x*z+z^2)) := by
  apply Prod.ext
  · simp only [twice]; ring
  · simp only [twice]
    calc
      _ = 4*x*z*(x*z*(4*n)+(x-z)^2*d) := by ring
      _ = _ := by rw [ratio]; ring

theorem differential_value (x z y w dx dz : K) :
    differential x z y w dx dz = (4*(dz*(x*y-z*w)^2), 4*(dx*(x*w-z*y)^2)) := by
  apply Prod.ext <;> simp only [differential] <;> ring

#print axioms start_value
#print axioms finish_value
#print axioms twice_value
#print axioms differential_value
end Chord.Extracted
