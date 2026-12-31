import Instance
import Progress
namespace Chord.Projective
open Chord.C90.Schedule
variable {n h : ℕ} [Fact (2*h+1).Prime] {Γ : Type} [AddCommGroup Γ]

structure Plan (n : ℕ) where
  raw : ℕ
  swap : Bool
  tail : List Bool
  odd : Bool
  visits : List (Fin n × Visit)

def readyBit (s : Frame (R h)) (v : Visit) : Bool :=
  let B := (kernel s v).1
  let ps := kernelList s.f B v.ell
  decide (B.2 ≠ 0 ∧ B.1 ≠ 0 ∧ (candidate s.f (event B v ps)).2 ≠ 0)

structure Walk (h n : ℕ) (Γ : Type) where
  frame : Frame (R h)
  state : State Γ n
  trace : Trace n

variable (degree : Fin n → Γ)

/-- Take the signed digit from the live residual array, overwriting any
    placeholder in the visit description. Every decision is recomputed. -/
def execute : List (Fin n × Visit) → Frame (R h) → State Γ n → Walk h n Γ
  | [], s, x => ⟨s,x,[]⟩
  | (i,v)::vs, s, x =>
    let k := {v with e := x.2 i}
    let bit := readyBit s k
    let r := execute vs (takeStep s k) (advance degree x (i,bit))
    {r with trace := (i,bit)::r.trace}

theorem execute_ok (vs : List (Fin n × Visit)) (s : Frame (R h)) (x : State Γ n)
    (nz : s.f.2 ≠ 0) :
    let r := execute degree vs s x
    r.frame.f.2 ≠ 0 ∧ r.state = r.trace.foldl (advance degree) x ∧
    r.trace.map Prod.fst = vs.map Prod.fst := by
  induction vs generalizing s x with
  | nil => exact ⟨nz,rfl,rfl⟩
  | cons iv vs ih =>
    obtain ⟨i,v⟩ := iv
    let k := {v with e := x.2 i}
    let B := (kernel s k).1
    let ps := kernelList s.f B k.ell
    have d : (takeStep s k).f.2 ≠ 0 := slot_denom _ nz (event B k ps)
    obtain ⟨last,same,proj⟩ := ih _ (advance degree x (i,readyBit s k)) d
    exact ⟨last,same,congrArg (List.cons i) proj⟩

structure Run (h n : ℕ) (Γ : Type) where
  final : R h
  state : State Γ n
  trace : Trace n
  ok : Bool

variable (bits : ℕ) (powBits : List Bool)

def run : List (Plan n) → R h → State Γ n → Run h n Γ
  | [], a, x => ⟨a,x,[],true⟩
  | b::bs, a, x =>
    let start := carriersFrame a (Carriers.param (2*h+1) bits b.raw) b.swap
    let r := execute degree b.visits (prepare start b.tail b.odd) x
    let more := run bs (normalize r.frame.f powBits) r.state
    ⟨more.final, more.state, r.trace ++ more.trace,
      decide (r.frame.f.2 ≠ 0) && more.ok⟩

def indices (bs : List (Plan n)) := bs.flatMap (fun b => b.visits.map Prod.fst)

theorem run_ok (bs : List (Plan n)) (a : R h) (x : State Γ n) :
    let r := run degree bits powBits bs a x
    r.ok = true ∧ r.state = r.trace.foldl (advance degree) x ∧
    r.trace.map Prod.fst = indices bs := by
  induction bs generalizing a x with
  | nil => exact ⟨rfl,rfl,rfl⟩
  | cons b bs ih =>
    let start := carriersFrame a (Carriers.param (2*h+1) bits b.raw) b.swap
    let s := prepare start b.tail b.odd
    let r := execute degree b.visits s x
    let u := run degree bits powBits bs (normalize r.frame.f powBits) r.state
    obtain ⟨d,same,proj⟩ := execute_ok degree b.visits s x one_ne_zero
    obtain ⟨cont,eq,rest⟩ := ih (normalize r.frame.f powBits) r.state
    change (decide (r.frame.f.2 ≠ 0) && u.ok) = true ∧
      u.state = (r.trace ++ u.trace).foldl (advance degree) x ∧
      (r.trace ++ u.trace).map Prod.fst = indices (b::bs)
    change r.frame.f.2 ≠ 0 at d
    change r.state = _ at same
    change u.state = u.trace.foldl (advance degree) r.state at eq
    change u.ok = true at cont
    change r.trace.map Prod.fst = _ at proj
    change u.trace.map Prod.fst = _ at rest
    refine ⟨by simp [d,cont],?_,?_⟩
    · rw [List.foldl_append,← same,eq]
    · rw [List.map_append,proj,rest]; rfl

/-- Status of the normalized action on an in-range coefficient.
    The group accumulator records requested signed updates. Identifying
    the final curve as that group action is a separate geometric result. -/
theorem finish_iff (bs : List (Plan n)) (a : R h) (x : State Γ n) (rng : InRange x) :
    let r := run degree bits powBits bs a x
    close r.state r.ok = some (total degree x) ↔
      ∀ j, (x.2 j).natAbs ≤ ready j r.trace := by
  let r := run degree bits powBits bs a x
  have inv := run_ok degree bits powBits bs a x
  change close r.state r.ok = some (total degree x) ↔ _
  rw [show r.state = r.trace.foldl (advance degree) x from inv.2.1]
  constructor
  · intro done
    exact ((completes_iff degree r.trace x rng r.ok).mp ⟨_,done⟩).2
  · intro enough
    obtain ⟨out,done⟩ := (completes_iff degree r.trace x rng r.ok).mpr ⟨inv.1,enough⟩
    rw [done,success degree r.trace x rng r.ok out done]

#print axioms execute_ok
#print axioms run_ok
#print axioms finish_iff
end Chord.Projective
