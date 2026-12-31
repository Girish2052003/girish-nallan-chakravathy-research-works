import Schedule

namespace Chord.C90.Schedule
variable {Γ : Type} [AddCommGroup Γ] {n : ℕ} (degree : Fin n → Γ)

/-- Number of available (not necessarily consumed) slots of one degree. -/
def ready (j : Fin n) : Trace n → ℕ
  | [] => 0
  | (i,b) :: rest => (if i = j ∧ b then 1 else 0) + ready j rest

theorem residual (trace : Trace n) (s : State Γ n) (range : InRange s) (j : Fin n) :
    ((trace.foldl (advance degree) s).2 j).natAbs = (s.2 j).natAbs - ready j trace := by
  induction trace generalizing s with
  | nil => simp [ready]
  | cons slot rest ih =>
    obtain ⟨i,b⟩ := slot
    rw [List.foldl_cons, ih _ (step_range degree s range (i,b)), ready]
    simp only [advance]
    by_cases h : i = j
    · subst i
      simp only [ite_true, true_and, remaining_bounds (s.2 j) (range j).1 (range j).2 b |>.2.2]
      cases b <;> by_cases he : s.2 j = 0 <;> simp [he]
      omega
    · simp [h]

theorem completes_iff (trace : Trace n) (s : State Γ n) (range : InRange s)
    (arith : Bool) :
    (∃ result, close (trace.foldl (advance degree) s) arith = some result) ↔
      arith = true ∧ ∀ j, (s.2 j).natAbs ≤ ready j trace := by
  have step (j : Fin n) : (trace.foldl (advance degree) s).2 j = 0 ↔
      (s.2 j).natAbs ≤ ready j trace := by
    have := residual degree trace s range j
    omega
  unfold close
  simp only [step]
  split <;> simp_all

/-- At each public index, readiness may depend on the complete private state. -/
def record (test : State Γ n → Fin n → Bool) : List (Fin n) → State Γ n → Trace n
  | [], _ => []
  | i::is, s =>
    let slot := (i,test s i)
    slot :: record test is (advance degree s slot)

theorem projection (test : State Γ n → Fin n → Bool) (is : List (Fin n)) (s : State Γ n) :
    (record degree test is s).map Prod.fst = is := by
  induction is generalizing s with
  | nil => rfl
  | cons i is ih => simp [record, ih]

theorem same_visits (a b : State Γ n) (f g : State Γ n → Fin n → Bool)
    (is : List (Fin n)) :
    (record degree f is a).map Prod.fst = (record degree g is b).map Prod.fst := by
  rw [projection, projection]

def prefixCount (n r : ℕ) :=
  min n (if r < 18 then 131 else if r < 24 then 24 else if r < 32 then 6 else 1)

def tally (n : ℕ) : ℕ × ℕ :=
  let sizes := (List.range 56).map (prefixCount n)
  (sizes.sum, (sizes.map fun k => (k+23)/24).sum)

theorem counts : tally 75 = (1566,110) ∧ tally 104 = (2088,128) ∧
    tally 131 = (2574,146) := by
  decide +kernel

#print axioms residual
#print axioms completes_iff
#print axioms projection
#print axioms same_visits
#print axioms counts
end Chord.C90.Schedule
