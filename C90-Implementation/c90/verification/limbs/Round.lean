import Rows

namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def multiplier (U B f : Nat) (first : List Nat) :=
  ((first.headD 0 * f) % U) % B

/-- This is the postcondition tested in round_case. The second row loses
    its first digit and the sum of the two high carries is narrowed. -/
def body (U B f x : Nat) (ps ys ts : List Nat) : List Nat :=
  let first := row U B x ys ts 0
  let m := multiplier U B f first.1
  let second := row U B m ps first.1 0
  second.1.tail ++ [((first.2 + second.2) % U) % B]

variable {U B p f x y t n v h k lo rest : Nat}
variable {ps ys ts : List Nat}

theorem radix_succ (B n : Nat) : B^(n+1) = B*B^n := by
  rw [Nat.pow_succ, Nat.mul_comm]

theorem low_prefix (eq : v + B^(n+1)*h = t) : v % B = t % B := by
  rw [← eq, radix_succ, Nat.mul_assoc B, Nat.add_mul_mod_self_left]

/-- Jointly discharge the two digit losses in the C loop. -/
theorem dropped_digits
    (hx : x<B) (hy : y<p) (ht : t<2*p) (room : 2*p ≤ B^(n+1))
    (hf : (1+f*p)%B=0) (hl : lo<B)
    (eq : numerator B p f t x y = lo + B*rest + B^(n+1)*(h+k)) :
    lo=0 ∧ h+k < B ∧ step B p f t x y = rest + B^n*(h+k) := by
  have zero := cancellation (x:=x) (y:=y) (t:=t) hf
  rw [eq, radix_succ, Nat.mul_assoc B, Nat.add_assoc, ← Nat.mul_add,
      Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt hl] at zero
  have whole := exact_step (x:=x) (y:=y) (t:=t) hf
  rw [eq, zero, Nat.zero_add, radix_succ, Nat.mul_assoc B, ← Nat.mul_add] at whole
  have reduced := Nat.eq_of_mul_eq_mul_left (by omega : 0 < B) whole
  refine ⟨zero, ?_, reduced⟩
  have bound := step_bound (f:=f) ht hx hy
  apply Nat.lt_of_not_ge
  intro bad
  have le := Nat.mul_le_mul_left (B^n) (show B ≤ h+k by omega)
  rw [← Nat.pow_succ] at le
  change B^(n+1) ≤ B^n*(h+k) at le
  omega

theorem body_exact (hu : B*B ≤ U) (hx : x<B) (hf : f<B)
    (hp : good B ps) (hy : good B ys) (ht : good B ts)
    (pl : ps.length=n+1) (yl : ys.length=n+1) (tl : ts.length=n+1)
    (room : 2 * number B ps ≤ B^(n+1))
    (factor : (1+f*number B ps)%B=0)
    (yval : number B ys < number B ps) (tval : number B ts < 2 * number B ps) :
    let out := body U B f x ps ys ts
    out.length=n+1 ∧ good B out ∧
    number B out = step B (number B ps) f (number B ts) x (number B ys) := by
  have hb : 0<B := by omega
  let first := row U B x ys ts 0
  let m := multiplier U B f first.1
  let second := row U B m ps first.1 0
  have fa := row_exact hu hx hb hy ht (tl.trans yl.symm)
  have fl : first.1.length = n+1 := fa.1.trans yl
  have fg : good B first.1 := fa.2.1
  have fe : number B first.1 + B^ys.length * first.2 =
      x * number B ys + number B ts + 0 := fa.2.2.2
  simp only [yl, Nat.add_zero] at fe
  have ml : m < B := Nat.mod_lt _ hb
  have me : m = correction B f (number B ts) x (number B ys) := by
    have hl : first.1.headD 0 < B := by rw [low_digit fg]; exact Nat.mod_lt _ hb
    unfold m multiplier correction
    rw [low_product hu hl hf, low_digit fg, low_prefix fe, Nat.add_comm (x * number B ys)]
  have sa := row_exact hu ml hb hp fg (fl.trans pl.symm)
  have sl : second.1.length = n+1 := sa.1.trans pl
  have sg : good B second.1 := sa.2.1
  have se : number B second.1 + B^ps.length * second.2 =
      m * number B ps + number B first.1 + 0 := sa.2.2.2
  obtain ⟨a, rs, shape⟩ : ∃ a rs, second.1 = a::rs := by
    cases e : second.1 with
    | nil => simp [e] at sl
    | cons a rs => exact ⟨a, rs, rfl⟩
  rw [shape, List.length_cons, Nat.succ.injEq] at sl
  simp only [shape, number, pl, Nat.add_zero] at se
  rw [shape] at sg
  simp only [good, List.forall_mem_cons] at sg
  have total : numerator B (number B ps) f (number B ts) x (number B ys) =
      a + B * number B rs + B^(n+1) * (first.2 + second.2) := by
    unfold numerator
    rw [← me, Nat.mul_add (B^(n+1))]
    omega
  have final := dropped_digits hx yval tval room factor sg.1 total
  have small : first.2 + second.2 < U :=
    Nat.lt_of_lt_of_le final.2.1 (Nat.le_trans (Nat.le_mul_of_pos_right B hb) hu)
  change (second.1.tail ++ [((first.2+second.2)%U)%B]).length=n+1 ∧
    good B (second.1.tail ++ [((first.2+second.2)%U)%B]) ∧
    number B (second.1.tail ++ [((first.2+second.2)%U)%B]) = _
  rw [shape, List.tail_cons, Nat.mod_eq_of_lt small, Nat.mod_eq_of_lt final.2.1]
  refine ⟨by simp [sl], ?_, ?_⟩
  · intro d hd
    simp only [List.mem_append, List.mem_singleton] at hd
    rcases hd with hd | hd
    · exact sg.2 d hd
    · subst d; exact final.2.1
  · rw [last_digit, sl, final.2.2]

#print axioms radix_succ
#print axioms low_prefix
#print axioms dropped_digits
#print axioms body_exact
end Chord.C90.Limbs
