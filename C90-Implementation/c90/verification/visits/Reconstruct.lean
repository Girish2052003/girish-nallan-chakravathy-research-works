import Mathlib.Data.List.FinRange
import Witness
namespace Chord.C90.Witness
open Schedule
variable {n : ℕ}
def slots (r : ℕ) (mask : Fin n → ℕ) : List (Fin n) → Trace n
  | [] => []
  | i::is =>
    let tail := slots r mask is
    if i.val < prefixCount n r then (i,decide (mask i % 2 = 1)) :: tail else tail

def rebuild : ℕ → ℕ → (Fin n → ℕ) → Trace n
  | 0, _, _ => []
  | k+1, r, mask =>
    slots r mask (List.finRange n) ++ rebuild k (r+1) (fun i => mask i / 2)

def counted (n i : ℕ) : ℕ → ℕ → ℕ → ℕ
  | 0, _, _ => 0
  | k+1, r, m =>
    (if i < prefixCount n r ∧ m%2 = 1 then 1 else 0) + counted n i k (r+1) (m/2)

theorem ready_append (j : Fin n) (a b : Trace n) :
    ready j (a ++ b) = ready j a + ready j b := by
  induction a with
  | nil => simp [ready]
  | cons h t ih =>
    obtain ⟨i,x⟩ := h
    simp [ready,ih,Nat.add_assoc]

theorem ready_slots (j : Fin n) (r : ℕ) (mask : Fin n → ℕ)
    (indices : List (Fin n)) (uniq : indices.Nodup) :
    ready j (slots r mask indices) =
    if j ∈ indices ∧ j.val < prefixCount n r ∧ mask j % 2 = 1 then 1 else 0 := by
  induction indices with
  | nil => simp [slots,ready]
  | cons i is ih =>
    obtain ⟨absent,rest⟩ := List.nodup_cons.mp uniq
    rw [slots]
    by_cases h : i = j
    · subst i
      by_cases visit : j.val < prefixCount n r <;>
        simp [visit, ready, ih rest, absent]
    · have h' := Ne.symm h
      by_cases visit : i.val < prefixCount n r <;>
        simp [visit, ready, ih rest, h, h']

theorem ready_rebuild (j : Fin n) (k r : ℕ) (mask : Fin n → ℕ) :
    ready j (rebuild k r mask) = counted n j.val k r (mask j) := by
  induction k generalizing r mask with
  | zero => simp [ready, rebuild, counted]
  | succ k ih =>
    rw [rebuild, ready_append, ready_slots j _ _ _ (List.nodup_finRange n), ih, counted]
    simp [List.mem_finRange]

def screen (n : ℕ) (rows : List Entry) : Bool :=
  rows.zipIdx.all fun pair =>
    decide (counted n pair.2 56 0 pair.1.2 = ones 56 pair.1.2)

def readRow (rows : List Entry) (i : Fin n) : Entry := rows[i.val]?.getD (0,0)

def replay (n : ℕ) (rows : List Entry) : Prop :=
  ∀ {Γ : Type} [AddCommGroup Γ] (degree : Fin n → Γ) (start : Γ),
    let s : State Γ n := (start, fun i => signed (readRow rows i))
    let trace := rebuild 56 0 (fun i : Fin n => (readRow rows i).2)
    close (trace.foldl (advance degree) s) true = some (total degree s)

theorem replay_of_pass {rows : List Entry} {batches status : ℕ}
    (passOK : pass n batches status rows = true)
    (screenOK : screen n rows = true) : replay n rows := by
  intro Γ grp degree start
  have len : rows.length = n := by
    simp only [pass, Bool.and_eq_true, decide_eq_true_eq] at passOK
    exact passOK.1.1.1
  let s : State Γ n := (start, fun i => signed (readRow rows i))
  let trace := rebuild 56 0 (fun i : Fin n => (readRow rows i).2)
  apply (certified degree s trace rows passOK ?_ true rfl).2.2.2
  intro i
  have bound : i.val < rows.length := by rw [len]; exact i.isLt
  have zipped : i.val < rows.zipIdx.length := by simpa using bound
  have eq := List.all_eq_true.mp screenOK _ (List.getElem_mem zipped)
  rw [List.getElem_zipIdx] at eq
  have rr : readRow rows i = rows[i.val] := by simp [readRow, bound]
  refine ⟨rows[i.val], List.getElem_mem bound, by simp [s,rr], ?_⟩
  rw [show trace = _ from rfl, ready_rebuild]
  simpa [rr] using eq

#print axioms ready_append
#print axioms ready_slots
#print axioms ready_rebuild
#print axioms replay_of_pass
end Chord.C90.Witness
