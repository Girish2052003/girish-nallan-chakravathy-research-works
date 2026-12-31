import Depth

/-! Conservative stack consumption along a chain of outstanding calls.
    Symbol zero is a terminal observation. Symbol one is collect. -/
namespace Chord.Stack

structure Arc where
  src : Nat
  dst : Nat
  offset : Nat
  delta : Nat
  deriving DecidableEq

def recurse (e : Arc) := e.src == 1 && e.dst == 1

/-- External activity is represented by a terminal edge and an extra allowance.
    A local frame observation is a terminal with no extra demand. -/
inductive Peak (edges : List Arc) (extra : Nat) : Nat → Nat → Nat → Prop where
  | terminal {e b} (atSite : e ∈ edges) (stop : e.dst = 0) (external : b ≤ extra) :
      Peak edges extra e.src 0 (e.delta + b)
  | descend {e n used} (atSite : e ∈ edges) (child : e.dst ≠ 0)
      (rest : Peak edges extra e.dst n used) :
      Peak edges extra e.src (n + (if recurse e then 1 else 0)) (e.delta + used)

/-- An incoming edge to collect reserves the maximum subchain. Once there,
    each self-call consumes one unit of the reservation. -/
def reserve (id n fee : Nat) := if id = 1 then n * fee else 0

def fits (potential : Nat → Nat) (fee : Nat) (e : Arc) :=
  decide (0 < e.src ∧
    if recurse e then e.delta ≤ fee
    else e.delta + potential e.dst + reserve e.dst 8 fee ≤ potential e.src)

def certified (edges : List Arc) (potential : Nat → Nat) (fee : Nat) :=
  (potential 0 == 0) && edges.all (fits potential fee)

variable {edges : List Arc} {potential : Nat → Nat} {fee extra start count used : Nat}

theorem arc_ineq (cert : certified edges potential fee = true) {e : Arc} (he : e ∈ edges) :
    0 < e.src ∧
    if recurse e then e.delta ≤ fee
    else e.delta + potential e.dst + reserve e.dst 8 fee ≤ potential e.src := by
  obtain ⟨_,alls⟩ := (Bool.and_eq_true _ _).mp cert
  have good := List.all_eq_true.mp alls e he
  exact of_decide_eq_true good

theorem path_bound (cert : certified edges potential fee = true)
    (peak : Peak edges extra start count used) (bound : count ≤ 8) :
    used ≤ potential start + reserve start count fee + extra := by
  induction peak with
  | @terminal e b member stop external =>
    have h := (arc_ineq cert member).2
    have r : recurse e = false := by simp [recurse,stop]
    simp only [r,Bool.false_eq_true,if_false] at h
    omega
  | @descend e n used member _ _ ih =>
    have h := (arc_ineq cert member).2
    have hsub : n ≤ 8 := by omega
    specialize ih hsub
    cases chk : recurse e
    · have mono : reserve e.dst n fee ≤ reserve e.dst 8 fee := by
        unfold reserve
        split
        · exact Nat.mul_le_mul_right fee hsub
        · exact Nat.le_refl _
      simp only [chk,Bool.false_eq_true,if_false] at h
      omega
    · simp only [chk,if_true] at h
      simp only [recurse,Bool.and_eq_true,beq_iff_eq] at chk
      obtain ⟨hs,hd⟩ := chk
      simp [reserve,hs,hd,recurse,Nat.add_mul] at ih ⊢
      omega

/-- A nonempty run of self-transfers is lifted from a single split chain,
    with one initial activation and one more per self-transfer. -/
def Counts (r : Nat) : Prop :=
  r = 0 ∨ ∃ n, n ≤ 131 ∧ Chain n (r+1)

theorem budget (cert : certified edges potential fee = true)
    (peak : Peak edges extra start count used) (valid : Counts count) (root : start ≠ 1) :
    used ≤ potential start + extra := by
  have limit : count ≤ 8 := by
    rcases valid with rfl | ⟨n,lim,path⟩
    · decide
    · have h := collect_limit lim path
      omega
  simpa [reserve,root] using path_bound cert peak limit

#print axioms arc_ineq
#print axioms path_bound
#print axioms budget
end Chord.Stack
