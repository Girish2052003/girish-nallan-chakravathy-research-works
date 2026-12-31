import Packed

/-! Digit-level semantics of the two out-of-place scans in iterate.c.
    B is the limb radix, U is the unsigned-long radix. In particular U may
    exceed B^2 when the small-limb configuration is used on an LP64 host. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def good (B : Nat) (xs : List Nat) := ∀ d ∈ xs, d < B

/-- A full unsigned multiplication and two unsigned additions, with
    reduction modulo U as in an unsigned-long expression. -/
def accum (U x y d c : Nat) := (x*y+d+c) % U

/-- This scan retains every digit and the high carry. The mismatch branch
    is unreachable when both input lists have the same length. -/
def row (U B x : Nat) : List Nat → List Nat → Nat → List Nat × Nat
  | y::ys, d::ds, c =>
    let z := accum U x y d c
    let r := row U B x ys ds (z/B)
    (z%B :: r.1, r.2)
  | _, _, c => ([], c)

variable {U B x y d c : Nat} {xs ys ds : List Nat}

theorem exact_accum (hu : B*B ≤ U) (hx : x<B) (hy : y<B) (hd : d<B) (hc : c<B) :
    accum U x y d c = x*y+d+c := by
  exact Nat.mod_eq_of_lt (Nat.lt_of_lt_of_le (digit_bound hx hy hd hc) hu)

theorem low_product (hu : B*B ≤ U) (hx : x<B) (hy : y<B) :
    (x*y % U) % B = x*y % B := by
  have sm := digit_bound hx hy (show 0<B by omega) (show 0<B by omega)
  rw [Nat.mod_eq_of_lt (show x*y < U by omega)]

theorem digits_bound (ok : good B xs) :
    number B xs < B^xs.length := by
  induction xs with
  | nil => simp [number]
  | cons a r ih =>
    simp only [good, List.forall_mem_cons] at ok
    have le := Nat.mul_le_mul_left B (Nat.succ_le_of_lt (ih ok.2))
    rw [Nat.mul_succ] at le
    rw [number, List.length_cons, Nat.pow_succ, Nat.mul_comm _ B]
    have := ok.1
    omega

theorem last_digit (B v : Nat) (xs : List Nat) :
    number B (xs ++ [v]) = number B xs + B^xs.length * v := by
  induction xs with
  | nil => simp [number]
  | cons a xs ih =>
    simp only [List.cons_append, List.length_cons, number, ih, Nat.pow_succ]
    rw [Nat.mul_comm (B^xs.length) B, Nat.mul_add, Nat.mul_assoc, Nat.add_assoc]

theorem low_digit (ok : good B xs) :
    xs.headD 0 = number B xs % B := by
  cases xs with
  | nil => simp [number]
  | cons a r =>
    have ha := ok a (by simp)
    simp [number, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt ha]

theorem row_exact (hu : B*B ≤ U) (hx : x < B) (hc : c < B)
    (hy : good B ys) (hd : good B ds) (size : ds.length = ys.length) :
    let r := row U B x ys ds c
    r.1.length = ys.length ∧ good B r.1 ∧ r.2 < B ∧
    number B r.1 + B^ys.length * r.2 = x * number B ys + number B ds + c := by
  induction ys generalizing ds c with
  | nil =>
    have : ds = [] := by simpa using size
    subst ds
    simp [row, good, number, hc]
  | cons y ys ih =>
    cases ds with
    | nil => simp at size
    | cons d ds =>
      simp only [good, List.forall_mem_cons] at hy hd
      simp only [List.length_cons, Nat.succ.injEq] at size
      have hh := carry_bound hx hy.1 hd.1 hc
      have facts := ih hh hy.2 hd.2 size
      dsimp only [row] at facts ⊢
      rw [exact_accum hu hx hy.1 hd.1 hc]
      refine ⟨by simp [facts.1], ?_, facts.2.2.1, ?_⟩
      · simp only [good, List.forall_mem_cons]
        exact ⟨Nat.mod_lt _ (by omega), facts.2.1⟩
      · rw [number, List.length_cons, Nat.pow_succ, Nat.mul_comm (B^ys.length) B,
            Nat.mul_assoc B (B^ys.length), Nat.add_assoc, ← Nat.mul_add, facts.2.2.2,
            number, number]
        simp only [Nat.mul_add]
        rw [Nat.mul_left_comm x B]
        have := Nat.mod_add_div (x*y+d+c) B
        omega

#print axioms exact_accum
#print axioms low_product
#print axioms digits_bound
#print axioms last_digit
#print axioms low_digit
#print axioms row_exact
end Chord.C90.Limbs
