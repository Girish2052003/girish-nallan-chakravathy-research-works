import ArraySource

/-! The three public top/last pairs used at context initialization.
    The 13 trial divisions allow the odd candidates 3 through 27.
    The next candidate 29 has square larger than every loop input. -/
namespace Chord.Abscissa.Array
open Chord.Certificates

def trial (i : ℕ) : ℕ → ℕ → Bool
  | 0,j => decide (j*j > i)
  | fuel+1,j =>
    if j*j ≤ i ∧ i%j ≠ 0 then trial i fuel (j+2)
    else decide (j*j > i)

def generated (top last : ℕ) :=
  ((List.range' 3 ((top-1)/2) 2).filter (fun i => trial i 13 3)) ++ [last]

theorem trial_stable (i j fuel extra : ℕ) (bound : i < (j+2*fuel)*(j+2*fuel)) :
    trial i (extra+fuel) j = trial i fuel j := by
  induction fuel generalizing j with
  | zero =>
    simp only [Nat.mul_zero,Nat.add_zero] at bound
    cases extra <;> simp [trial,bound,not_le.mpr bound]
  | succ fuel ih =>
    rw [Nat.add_succ,trial,trial]
    split
    · exact ih (j+2) (by rwa [show j+2+2*fuel = j+2*(fuel+1) by omega])
    · rfl

theorem sufficient (i extra : ℕ) (small : i ≤ 739) :
    trial i (extra+13) 3 = trial i 13 3 :=
  trial_stable _ _ _ _ (by omega)

theorem progression (i top : ℕ) :
    i ∈ List.range' 3 ((top-1)/2) 2 ↔ 3 ≤ i ∧ i ≤ top ∧ i%2=1 := by
  rw [List.mem_range']
  constructor
  · rintro ⟨j,b,e⟩
    omega
  · rintro ⟨a,b,c⟩
    exact ⟨(i-3)/2,by omega,by omega⟩

set_option maxHeartbeats 5000000 in
set_option maxRecDepth 8192 in
theorem generated128 : generated 379 701 = factors128 := by decide +kernel

set_option maxHeartbeats 5000000 in
set_option maxRecDepth 8192 in
theorem generated192 : generated 569 607 = factors192 := by decide +kernel

set_option maxHeartbeats 5000000 in
set_option maxRecDepth 8192 in
theorem generated256 : generated 739 911 = factors256 := by decide +kernel

#print axioms trial_stable
#print axioms sufficient
#print axioms progression
#print axioms generated128
#print axioms generated192
#print axioms generated256
end Chord.Abscissa.Array
