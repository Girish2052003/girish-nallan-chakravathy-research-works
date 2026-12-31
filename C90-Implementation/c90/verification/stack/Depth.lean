import Std
namespace Chord.Stack
inductive Chain : Nat → Nat → Prop where
  | stop {n : Nat} (pos : 0 < n) : Chain n 1
  | left {n d : Nat} (more : 2 ≤ n) (child : Chain (n/2) d) : Chain n (d+1)
  | right {n d : Nat} (more : 2 ≤ n) (child : Chain (n-n/2) d) : Chain n (d+1)
theorem chain_bound {n d : Nat} (path : Chain n d) (k : Nat) (fits : n ≤ 2^k) :
    d ≤ k + 1 := by
  induction path generalizing k with
  | stop => omega
  | left more _ ih =>
    cases k with
    | zero => simp at fits; omega
    | succ k =>
      rw [Nat.pow_succ] at fits
      have := ih k (by omega)
      omega
  | right more _ ih =>
    cases k with
    | zero => simp at fits; omega
    | succ k =>
      rw [Nat.pow_succ] at fits
      have := ih k (by omega)
      omega
theorem collect_limit {n d : Nat} (count : n ≤ 131) (path : Chain n d) :
    d ≤ 9 := chain_bound path 8 (by omega)
#print axioms collect_limit
end Chord.Stack
