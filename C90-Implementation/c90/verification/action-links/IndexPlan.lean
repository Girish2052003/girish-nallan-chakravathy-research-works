import Mathlib.Data.List.FinRange
import Progress

/-! The 56 public rounds. A chunk starts at the prior start plus 24,
    independently of the size of the last chunk or a private value. -/
namespace Chord.ActionLinks
open Chord.C90.Schedule

variable {n : ℕ}

def chunks (xs : List (Fin n)) (start : ℕ) : ℕ → List (List (Fin n))
  | 0 => []
  | k+1 => ((xs.drop start).take 24) :: chunks xs (start+24) k

theorem chunk_count (xs : List (Fin n)) (start k : ℕ) :
    (chunks xs start k).length = k := by
  induction k generalizing start <;> simp [chunks, *]

theorem chunk_order (xs : List (Fin n)) (k start : ℕ) (fits : xs.length ≤ start+24*k) :
    (chunks xs start k).flatten = xs.drop start := by
  induction k generalizing start with
  | zero =>
    rw [List.drop_of_length_le (by simpa using fits)]
    rfl
  | succ k ih =>
    rw [chunks,List.flatten_cons,ih _ (by omega),← List.drop_drop,List.take_append_drop]

def roundIndices (n r : ℕ) :=
  let stop := prefixCount n r
  chunks ((List.finRange n).take stop) 0 ((stop+23)/24)

def schedule (n : ℕ) := (List.range 56).flatMap (roundIndices n)

theorem round_order (n r : ℕ) :
    (roundIndices n r).flatten = (List.finRange n).take (prefixCount n r) := by
  simp only [roundIndices]
  rw [chunk_order,List.drop_zero]
  rw [List.length_take]
  omega

theorem round_sizes (n r : ℕ) :
    (roundIndices n r).flatten.length = prefixCount n r ∧
    (roundIndices n r).length = (prefixCount n r+23)/24 := by
  refine ⟨?_,chunk_count ..⟩
  rw [round_order,List.length_take,List.length_finRange]
  exact min_eq_left (min_le_left _ _)

theorem schedule_bounds {is : List (Fin n)} (mem : is ∈ schedule n) :
    is.Sublist (List.finRange n) := by
  obtain ⟨r,_,part⟩ := List.mem_flatMap.mp mem
  have sub := List.sublist_flatten_of_mem part
  rw [round_order] at sub
  exact sub.trans (List.take_sublist _ _)

theorem sizes_sum (rs : List ℕ) :
    (rs.flatMap (roundIndices n)).flatten.length = (rs.map (prefixCount n)).sum ∧
    (rs.flatMap (roundIndices n)).length =
      ((rs.map (prefixCount n)).map fun k => (k+23)/24).sum := by
  induction rs with
  | nil => simp
  | cons r rs ih =>
    simp only [List.flatMap_cons,List.flatten_append,List.length_append,ih.1,ih.2,
      (round_sizes n r).1,(round_sizes n r).2,List.map_cons,List.sum_cons]
    exact ⟨trivial,trivial⟩

theorem costs (n : ℕ) :
    (schedule n).flatten.length = (tally n).1 ∧ (schedule n).length = (tally n).2 :=
  sizes_sum (List.range 56)

theorem step_bound (n : ℕ) : (schedule n).length ≤ 336 := by
  have limit (rs : List ℕ) : (rs.flatMap (roundIndices n)).length ≤ 6*rs.length := by
    induction rs with
    | nil => simp
    | cons r rs ih =>
      have bound : prefixCount n r ≤ 131 := by
        unfold prefixCount
        split_ifs <;> omega
      rw [List.flatMap_cons,List.length_append,(round_sizes n r).2,List.length_cons]
      omega
  have work := limit (List.range 56)
  rw [List.length_range] at work
  exact work

#print axioms chunk_count
#print axioms chunk_order
#print axioms round_order
#print axioms round_sizes
#print axioms schedule_bounds
#print axioms sizes_sum
#print axioms costs
#print axioms step_bound
end Chord.ActionLinks
