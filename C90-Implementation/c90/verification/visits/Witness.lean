import Progress
namespace Chord.C90.Witness
open Schedule
abbrev Entry := ℕ × ℕ
def ones : ℕ → ℕ → ℕ
  | 0, _ => 0
  | n+1, mask => mask%2 + ones n (mask/2)
def signed (row : Entry) : ℤ := (row.1 : ℤ) - 8
def good (row : Entry) : Bool :=
  row.1 < 16 && row.2 < 2^56 && (signed row).natAbs ≤ ones 56 row.2
def pass (n batches status : ℕ) (rows : List Entry) : Bool :=
  decide (rows.length = n) && decide (batches = (tally n).2) &&
    decide (status = 1) && rows.all good
theorem certified {Γ : Type} [AddCommGroup Γ] {n batches status : ℕ}
    (degree : Fin n → Γ) (s : State Γ n) (trace : Trace n) (rows : List Entry)
    (evidence : pass n batches status rows = true)
    (observations : ∀ i, ∃ row ∈ rows, s.2 i = signed row ∧ ready i trace = ones 56 row.2)
    (arithmetic : Bool) (finish : arithmetic = true) :
    rows.length = n ∧ batches = (tally n).2 ∧ status = 1 ∧
    close (trace.foldl (advance degree) s) arithmetic = some (total degree s) := by
  simp only [pass, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at evidence
  obtain ⟨⟨⟨len,visits⟩,ok⟩,all⟩ := evidence
  have info (i : Fin n) : (-8 ≤ s.2 i ∧ s.2 i ≤ 7) ∧ (s.2 i).natAbs ≤ ready i trace := by
    obtain ⟨r, mem, val, cnt⟩ := observations i
    have test := all r mem
    simp only [good, Bool.and_eq_true, decide_eq_true_eq] at test
    rw [val,cnt]
    refine ⟨?_,test.2⟩
    unfold signed
    omega
  have rng : InRange s := fun i => (info i).1
  obtain ⟨result,completed⟩ := (completes_iff degree trace s rng arithmetic).mpr
    ⟨finish,fun i => (info i).2⟩
  exact ⟨len,visits,ok,by rw [completed,success degree trace s rng arithmetic result completed]⟩
#print axioms certified
end Chord.C90.Witness
