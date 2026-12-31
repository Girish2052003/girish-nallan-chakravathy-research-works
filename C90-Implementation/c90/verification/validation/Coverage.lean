import Traversal

namespace Chord.Validation
open Chord.Certificates

def covered (qs : List ℕ) (s : ℕ → Bool) := qs.filter s
def missing (qs : List ℕ) (s : ℕ → Bool) := qs.filter fun i => !s i

variable {G : Type} [AddGroup G] [DecidableEq G]

def walk (qs : List ℕ) (s : ℕ → Bool) (x : G) : List ℕ :=
  let rest := missing qs s
  visit rest.length rest ((4*(covered qs s).prod) • x)

/-- Testing a particular degree has the same mathematical meaning after
    any set of earlier successes. Prior successes change the start scalar
    and remove tests from the tree. -/
theorem walk_exact {qs : List ℕ} (nd : qs.Nodup)
    (s : ℕ → Bool) (x : G) (q : ℕ) :
    q ∈ walk qs s x ↔ q ∈ qs ∧ s q = false ∧ (4*(qs.erase q).prod) • x ≠ 0 := by
  have perm : (covered qs s ++ missing qs s).Perm qs := List.filter_append_perm s qs
  have rest : (missing qs s).Nodup := nd.filter _
  unfold walk
  dsimp only
  rw [visit_exact _ _ _ (le_refl _) rest]
  by_cases h : s q = true
  · simp [missing,h]
  · have no : q ∉ covered qs s := by simp [covered,h]
    have eq := (perm.erase q).prod_eq
    rw [List.erase_append_right _ no,List.prod_append] at eq
    rw [←mul_nsmul,Nat.mul_assoc,eq]
    simp [missing,h,and_assoc]

def record (qs : List ℕ) (s : ℕ → Bool) (x : G) (q : ℕ) : Bool :=
  s q || decide (q ∈ walk qs s x)

theorem record_exact {qs : List ℕ} (nd : qs.Nodup)
    (s : ℕ → Bool) (x : G) (q : ℕ) :
    record qs s x q = true ↔ s q = true ∨ (q ∈ qs ∧ (4*(qs.erase q).prod) • x ≠ 0) := by
  simp only [record,Bool.or_eq_true,decide_eq_true_eq,walk_exact nd]
  cases s q <;> simp

/-- All input points in a modeled finite scan, past the first accepting
    prefix if necessary. -/
def scan (qs : List ℕ) (s : ℕ → Bool) : List G → ℕ → Bool
  | [] => s
  | x :: xs => scan qs (record qs s x) xs

theorem scan_exact {qs : List ℕ} (nd : qs.Nodup)
    (s : ℕ → Bool) (xs : List G) (q : ℕ) :
    scan qs s xs q = true ↔
    s q = true ∨ (q ∈ qs ∧ ∃ x ∈ xs, (4*(qs.erase q).prod) • x ≠ 0) := by
  induction xs generalizing s with
  | nil => simp [scan]
  | cons x xs ih =>
    rw [scan,ih,record_exact nd]
    simp only [List.mem_cons,or_and_right,exists_or,exists_eq_left]
    tauto

#print axioms walk_exact
#print axioms record_exact
#print axioms scan_exact
end Chord.Validation
