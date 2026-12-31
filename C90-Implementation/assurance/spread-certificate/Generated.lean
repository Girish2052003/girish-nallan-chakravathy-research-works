import Certificates

/-! Functional transcription of the two loops in ch_init in field.c.
    The inductive relations describe their ordinary unbounded semantics.
    The finite recursive evaluators have enough iterations for all three
    public profiles. -/
namespace Chord.PrimeGeneration
open Chord.Certificates

def guard (i j : Nat) := decide (j*j ≤ i ∧ i%j ≠ 0)

inductive Trial (i : Nat) : Nat → Nat → Prop
  | stop (j) (done : guard i j = false) : Trial i j j
  | next {j result} (step : guard i j = true) (rest : Trial i (j+2) result) : Trial i j result

def test (i : Nat) : Nat → Nat → Nat
  | 0,j => j
  | r+1,j => if guard i j then test i r (j+2) else j

theorem test_valid (i r j : Nat) (enough : i < (j + 2*r)*(j + 2*r)) :
    Trial i j (test i r j) := by
  induction r generalizing j with
  | zero =>
    simp only [Nat.mul_zero,Nat.add_zero] at enough
    exact Trial.stop j (by simp [guard,Nat.not_le_of_lt enough])
  | succ r ih =>
    rw [test]
    cases e : guard i j with
    | false => exact Trial.stop j e
    | true =>
      apply Trial.next e
      apply ih
      rw [show j+2+2*r = j+2*(r+1) by omega]
      exact enough

theorem trial_unique {i j a b : Nat} (x : Trial i j a) (y : Trial i j b) : a = b := by
  induction x generalizing b with
  | stop j done =>
    cases y with
    | stop => rfl
    | next step _ => simp [done] at step
  | next step _ ih =>
    cases y with
    | stop _ done => simp [done] at step
    | next _ rest => exact ih rest

def keep (i j : Nat) (xs : List Nat) := if i < j*j then i::xs else xs

inductive Scan (top : Nat) : Nat → List Nat → Prop
  | stop (i) (done : top < i) : Scan top i []
  | next {i j xs} (step : i ≤ top) (inner : Trial i 3 j)
      (rest : Scan top (i+2) xs) : Scan top i (keep i j xs)

def scan (top : Nat) : Nat → Nat → List Nat
  | 0,_ => []
  | r+1,i => if i ≤ top then keep i (test i 13 3) (scan top r (i+2)) else []

theorem scan_valid (top r i : Nat) (small : top ≤ 739) (enough : top < i+2*r) :
    Scan top i (scan top r i) := by
  induction r generalizing i with
  | zero => exact Scan.stop i (by omega)
  | succ r ih =>
    rw [scan]
    split
    · rename_i h
      exact Scan.next h (test_valid i 13 3 (by omega)) (ih _ (by omega))
    · exact Scan.stop i (by omega)

theorem scan_unique {top i : Nat} {xs ys : List Nat}
    (x : Scan top i xs) (y : Scan top i ys) : xs = ys := by
  induction x generalizing ys with
  | stop i done =>
    cases y with
    | stop => rfl
    | next step _ _ => omega
  | next step h _ ih =>
    cases y with
    | stop _ done => omega
    | next _ h' rest => rw [trial_unique h h',ih rest]

def generated (top last : Nat) := scan top 369 3 ++ [last]

theorem generated_iff {top last : Nat} (small : top ≤ 739) (qs : List Nat) :
    generated top last = qs ↔ ∃ xs, Scan top 3 xs ∧ xs ++ [last] = qs := by
  have good := scan_valid top 369 3 small (by omega)
  constructor
  · exact fun eq => ⟨_,good,eq⟩
  · rintro ⟨xs,hs,eq⟩
    rw [generated,scan_unique good hs,eq]

set_option maxRecDepth 8192
set_option maxHeartbeats 4000000
theorem generated128 : generated 379 701 = factors128 := by decide +kernel
theorem generated192 : generated 569 607 = factors192 := by decide +kernel
theorem generated256 : generated 739 911 = factors256 := by decide +kernel

#print axioms test_valid
#print axioms trial_unique
#print axioms scan_valid
#print axioms scan_unique
#print axioms generated_iff
#print axioms generated128
#print axioms generated192
#print axioms generated256
end Chord.PrimeGeneration
