import LimbScan

namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def scale (U B x : Nat) : List Nat → Nat → List Nat × Nat
  | [], c => ([], c)
  | a::xs, c =>
    let t := (x*a+c)%U
    let r := scale U B x xs (t/B)
    (t%B::r.1, r.2)

/-- The tail is processed first, since the current dividend includes the
    remainder from the word of next higher significance. -/
def divide (U B x : Nat) : List Nat → List Nat × Nat
  | [] => ([],0)
  | a::xs =>
    let r := divide U B x xs
    let t := (r.2 * B + a) % U
    ((t/x)%B::r.1,t%x)

def halves (B : Nat) : List Nat → List Nat × Nat
  | [] => ([],0)
  | a::xs =>
    let r := halves B xs
    ((a/2 + r.2*(B/2))::r.1,a%2)

variable {U B x a c : Nat} {xs : List Nat}

theorem scale_row (U B x c : Nat) (xs : List Nat) :
    scale U B x xs c = row U B x xs (List.replicate xs.length 0) c := by
  induction xs generalizing c with
  | nil => simp [scale,row]
  | cons a xs ih =>
    simp [scale,row,accum,List.replicate_succ,ih]

theorem scale_mod (hu : B*B≤U) (hx : x<B) (ok : good B xs) :
    let r := scale U B x xs 0
    r.1.length=xs.length ∧ good B r.1 ∧
    number B r.1=(x*number B xs)%(B^xs.length) := by
  have zeros : ∀ n : Nat, number B (List.replicate n 0) = 0 := by
    intro n
    induction n with
    | zero => rfl
    | succ m ih => simp [List.replicate_succ,number,ih]
  have zg : good B (List.replicate xs.length 0) := by
    intro d mem
    have := (List.mem_replicate.mp mem).2
    omega
  have work := row_exact hu hx (show 0<B by omega) ok zg (List.length_replicate ..)
  dsimp only
  rw [scale_row]
  refine ⟨work.1,work.2.1,?_⟩
  have val := work.2.2.2
  rw [zeros,Nat.add_zero] at val
  have small := digits_bound work.2.1
  rw [work.1] at small
  rw [← val,Nat.add_mul_mod_self_left,Nat.mod_eq_of_lt small]

theorem div_step (hu : B*B≤U) (hx : x<B) (hc : c<x) (ha : a<B) :
    c*B+a < U ∧ (c*B+a)/x < B ∧ (c*B+a)%x < x := by
  have le : c*B+B ≤ x*B := by
    rw [← Nat.succ_mul]
    exact Nat.mul_le_mul_right _ hc
  have ub := Nat.mul_le_mul_right B (Nat.le_of_lt hx)
  refine ⟨by omega, (Nat.div_lt_iff_lt_mul (by omega : 0<x)).2 ?_, Nat.mod_lt _ (by omega)⟩
  rw [Nat.mul_comm B x]
  omega

theorem div_exact (hu : B*B≤U) (hx : x<B) (pos : 0<x) (ok : good B xs) :
    let r := divide U B x xs
    r.1.length = xs.length ∧ good B r.1 ∧ r.2 < x ∧
    number B r.1*x+r.2 = number B xs := by
  induction xs with
  | nil => simp [divide,good,number,pos]
  | cons a xs ih =>
    simp only [good,List.forall_mem_cons] at ok
    have rest := ih ok.2
    have hh := div_step hu hx rest.2.2.1 ok.1
    dsimp only [divide]
    rw [Nat.mod_eq_of_lt hh.1,Nat.mod_eq_of_lt hh.2.1]
    refine ⟨by simp [rest.1], ?_, hh.2.2, ?_⟩
    · simp only [good,List.forall_mem_cons]
      exact ⟨hh.2.1,rest.2.1⟩
    · rw [number, number, ← rest.2.2.2, Nat.add_mul, Nat.mul_add B,
          Nat.mul_assoc B, Nat.mul_comm B (divide U B x xs).2, Nat.mul_comm _ x]
      have := Nat.div_add_mod ((divide U B x xs).2*B+a) x
      omega

theorem div_value (hu : B*B≤U) (hx : x<B) (pos : 0<x) (ok : good B xs) :
    let r := divide U B x xs
    number B r.1=number B xs / x ∧ r.2=number B xs % x := by
  have work := div_exact hu hx pos ok
  dsimp only
  rw [← work.2.2.2, Nat.add_comm (_*x), Nat.add_mul_div_right _ _ pos,
      Nat.div_eq_of_lt work.2.2.1, Nat.zero_add, Nat.add_mul_mod_self_right,
      Nat.mod_eq_of_lt work.2.2.1]
  exact ⟨rfl,rfl⟩

theorem halves_div (hu : B*B≤U) (hb : 2<B) (even : B%2=0) (ok : good B xs) :
    halves B xs = divide U B 2 xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    simp only [good,List.forall_mem_cons] at ok
    have rem := (div_exact hu hb (by decide) ok.2).2.2.1
    have step := div_step hu hb rem ok.1
    dsimp only [halves,divide]
    rw [ih ok.2, Nat.mod_eq_of_lt step.1, Nat.mod_eq_of_lt step.2.1]
    rcases (show (divide U B 2 xs).2=0 ∨ (divide U B 2 xs).2=1 by omega) with hh|hh
    · simp [hh]
    · simp only [hh,Nat.one_mul,Prod.mk.injEq,List.cons.injEq]
      exact ⟨⟨by omega,trivial⟩,by omega⟩

theorem halves_exact (hu : B*B≤U) (hb : 2<B) (even : B%2=0) (ok : good B xs) :
    let r := halves B xs
    r.1.length=xs.length ∧ good B r.1 ∧
    number B r.1=number B xs / 2 ∧ r.2=number B xs%2 := by
  dsimp only
  rw [halves_div hu hb even ok]
  have work := div_exact hu hb (by decide) ok
  exact ⟨work.1,work.2.1,div_value hu hb (by decide) ok⟩

#print axioms scale_row
#print axioms scale_mod
#print axioms div_step
#print axioms div_exact
#print axioms div_value
#print axioms halves_div
#print axioms halves_exact
end Chord.C90.Limbs
