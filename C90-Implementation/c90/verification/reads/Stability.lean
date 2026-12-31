import Read
import PublicData

/-! Link selected machine-load descriptors to the public prefixes.
The directory uses indexes into the actual per-symbol list of spans. -/
namespace Chord.C90.Trace.Reads

inductive Origin where
  | metadata
  | degree
  | rotation

structure Directory where
  index : Nat
  pc : Nat
  source : Origin

def origin (f : Fetch) : Origin → Nat
  | .rotation => 384
  | _ => f.region.lo

def capacity : Origin → Nat
  | .rotation => 100
  | _ => 576

def refers (rows : List Fetch) (d : Directory) : Bool :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ origin r d.source ≤ r.first ∧
            r.last+r.width ≤ origin r d.source + capacity d.source)

def StableReads (rows : List Fetch) (dir : List Directory) : Prop :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
    ∀ offset, r.first ≤ offset → offset ≤ r.last →
      ∀ left right : Nat,
      left % 256^(capacity d.source) = right % 256^(capacity d.source) →
      extract left (offset-origin r d.source) r.width =
      extract right (offset-origin r d.source) r.width

/-- Two memories can differ outside the selected prefix. Their values
at a matched offset within the span necessarily agree. -/
theorem stable_reads {rows : List Fetch} {dir : List Directory}
    (pass : dir.all (refers rows) = true) : StableReads rows dir := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold refers at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro offset low high left right same
    have inRange : offset-origin r d.source+r.width ≤ capacity d.source := by omega
    rw [← extract_prefix (m:=left) inRange, same, extract_prefix inRange]

#print axioms stable_reads
end Chord.C90.Trace.Reads
