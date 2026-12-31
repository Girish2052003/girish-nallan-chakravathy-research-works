import Setup

/-! Loop models for the byte wipe and the reverse output stores of
ch_write. Addresses and cursors have the 64-bit wrap behavior of the
matched instructions. -/
namespace Chord.C90.Trace.Ranges

theorem clear_exact {base len p : Nat} (span : base+len < 2^64) :
    ClearVisit base len p ↔ base ≤ p ∧ p < base+len := by
  constructor
  · intro event
    exact (clear_bounds span event).1
  · rintro ⟨le,lt⟩
    induction p with
    | zero =>
      have eq : base = 0 := by omega
      subst base
      exact .enter (by omega)
    | succ p ih =>
      by_cases endpt : p+1 = base
      · rw [endpt]
        exact .enter (by omega)
      have next := Nat.mod_eq_of_lt (show p+1 < 2^64 by omega)
      have ne : (p+1)%2^64 ≠ (base+len)%2^64 := by
        rw [next,Nat.mod_eq_of_lt span]
        omega
      have h := ClearVisit.back (ih (by omega) (by omega)) ne
      rwa [next] at h

def retreat (p : Nat) := (p+2^64-1)%2^64

theorem retreat_back {p : Nat} (small : p < 2^64) :
    (retreat p + 1) % 2^64 = p := by
  unfold retreat
  omega

/-- At the head of the loop, RAX is the index and RSI holds the
    pre-decrement destination cursor. R9 is min (len-1) (capacity-1). -/
inductive WriteVisit (base len capacity : Nat) : Nat → Nat → Prop where
  | enter (nz : len ≠ 0) :
      WriteVisit base len capacity 0 ((base+(len-1)) % 2^64)
  | back {i cursor : Nat} (prev : WriteVisit base len capacity i cursor)
      (jae : (i+1) % 2^64 ≤ min (len-1) (capacity-1)) :
      WriteVisit base len capacity ((i+1)%2^64) (retreat cursor)

theorem write_invariant {base len capacity i cursor : Nat}
    (span : base+len < 2^64) (event : WriteVisit base len capacity i cursor) :
    i < len ∧ cursor = base+(len-1-i) := by
  induction event with
  | enter nz => exact ⟨by omega, Nat.mod_eq_of_lt (by omega)⟩
  | @back i cursor prev jae ih =>
    rw [Nat.mod_eq_of_lt (show i+1 < 2^64 by omega)] at jae ⊢
    unfold retreat
    omega

/-- The measured builds contain a short-tail transfer to memset for
    longer requests. If the requested length fits, every visit writes
    one destination byte and falling through the first comparison
    always takes the exit before the tail call. -/
theorem write_bounds {base len capacity i cursor : Nat}
    (span : base+len < 2^64) (fits : len ≤ capacity)
    (event : WriteVisit base len capacity i cursor) :
    Inside ⟨base,base+len⟩ ((retreat cursor + 1) % 2^64) ∧
    (min (len-1) (capacity-1) < (i+1)%2^64 → (i+1)%2^64 = len) := by
  have inv := write_invariant span event
  rw [retreat_back (show cursor < 2^64 by omega),
      Nat.mod_eq_of_lt (show i+1 < 2^64 by omega)]
  simp only [Inside]
  omega

/-- Every requested byte occurs in the modeled visit set. -/
theorem write_exact {base len capacity i : Nat}
    (span : base+len < 2^64) (fits : len ≤ capacity) (lt : i < len) :
    WriteVisit base len capacity i (base+(len-1-i)) := by
  induction i with
  | zero =>
    have h := WriteVisit.enter (base := base) (capacity := capacity)
               (show len ≠ 0 by omega)
    rwa [Nat.mod_eq_of_lt (show base+(len-1) < 2^64 by omega)] at h
  | succ i ih =>
    have next := Nat.mod_eq_of_lt (show i+1 < 2^64 by omega)
    have h := WriteVisit.back (ih (by omega)) (by rw [next]; omega)
    rw [next] at h
    rw [show retreat (base+(len-1-i)) = base+(len-1-(i+1)) from by
          unfold retreat
          omega] at h
    exact h

theorem write_source {base len capacity i cursor w b : Nat}
    (span : base+len < 2^64) (fits : len ≤ capacity)
    (mode : (w = 2 ∧ capacity = 130) ∨ (w = 4 ∧ capacity = 132))
    (byte : b < w) (event : WriteVisit base len capacity i cursor) :
    w*(i/w)+b < capacity := by
  have inv := write_invariant span event
  rcases mode with ⟨rfl,rfl⟩|⟨rfl,rfl⟩ <;> omega

#print axioms clear_exact
#print axioms retreat_back
#print axioms write_invariant
#print axioms write_bounds
#print axioms write_exact
#print axioms write_source

end Chord.C90.Trace.Ranges
