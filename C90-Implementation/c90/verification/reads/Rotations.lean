import Header

namespace Chord.C90.Trace.Reads

def rhoSite (rows : List Fetch) (d : Directory) :=
  match rows[d.index]?, d.source with
  | some r, .rotation =>
    decide (r.pc = d.pc ∧ r.width = 4 ∧ 384 ≤ r.first ∧
            r.last + r.width ≤ 484 ∧ r.region.lo = 0)
  | _, _ => false

def RotationReads (table : Nat) (rows : List Fetch) (dir : List Directory) :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ off, r.first ≤ off → off ≤ r.last → (off-384)%4 = 0 →
    ∃ h : (off-384)/4 < rho.length,
    ∀ s : Store, ∀ addr, little s (addr+384) 100 = table →
      little s (addr+off) r.width = rho[(off-384)/4] ∧ rho[(off-384)/4] < 64

theorem rotations {table : Nat} {rows : List Fetch} {dir : List Directory}
    (data : PublicRotations table) (pass : dir.all (rhoSite rows) = true) :
    RotationReads table rows dir := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold rhoSite at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    cases t : d.source with
    | degree | metadata => simp [h,t] at ref
    | rotation =>
      simp only [h,t,decide_eq_true_eq] at ref
      refine ⟨r,rfl,ref.1,?_⟩
      intro off low high aligned
      have count : rho.length = 25 := rfl
      have lt : (off-384)/4 < rho.length := by omega
      refine ⟨lt,?_⟩
      intro s addr stable
      have word := data.2 table (Nat.mod_eq_of_lt data.1) _ lt
      have room : 4*((off-384)/4)+4 ≤ 100 := by omega
      rw [show addr+off = addr+384+4*((off-384)/4) by omega,ref.2.1,← read_part room,
          stable]
      exact word

#print axioms rotations
end Chord.C90.Trace.Reads
