import Sampling

namespace Chord.C90.Loop
open Chord.C90.Control Chord.C90.Control.Sampling

abbrev State (m : Nat) := Bool × Bytes m
abbrev Next (m : Nat) := Nat → State m → Option (Draw m) → Option (State m)

/-- The only states admitted at the cut in the C loop. In particular,
    the bytes of a not-yet-selected value are all zero. -/
def Live (i : Nat) (s : State m) :=
  (i = 0 → s.1 = false) ∧ (s.1 = false → s.2 = zero m)

def transition (s : State m) : Option (Draw m) → Option (State m)
  | none => none
  | some a => some (s.1 || a.below, if s.1 then s.2 else if a.below then a.bytes else zero m)

/-- A normally returning iteration, or the terminal provider failure,
    with the byte and status postconditions from sample_case. -/
def StepContract (f : Next m) :=
  ∀ i, i < 256 → ∀ s, Live i s → ∀ d, f i s d = transition s d

def consume (f : Next m) (i : Nat) (s : State m) :
    Draws m → Nat × Option (State m)
  | [] => (i, some s)
  | a :: xs =>
    match f i s a with
    | none => (i+1, none)
    | some t => consume f (i+1) t xs

def calls : Draws m → Nat
  | [] => 0
  | none :: _ => 1
  | some _ :: xs => calls xs + 1

theorem init_live (m : Nat) : Live 0 (false,zero m) :=
  ⟨fun _ => rfl,fun _ => rfl⟩

theorem success_step {i : Nat} {s : State m} (h : Live i s) (a : Draw m) :
    transition s (some a) = some (s.1 || a.below, pick s.2 a.bytes (a.below && !s.1)) := by
  cases hs : s.1 <;> cases ha : a.below <;>
    simp [transition,hs,ha]
  exact (h.2 hs).symm

theorem preserve {i : Nat} {s : State m} (h : Live i s) (a : Draw m) :
    Live (i+1) (s.1 || a.below, pick s.2 a.bytes (a.below && !s.1)) := by
  constructor
  · omega
  · cases hs : s.1 <;> cases ha : a.below <;> simp
    exact h.2 hs

theorem consume_exact {f : Next m} (spec : StepContract f)
    (xs : Draws m) {i : Nat} {s : State m} (live : Live i s) (room : i + xs.length ≤ 256) :
    consume f i s xs = (i + calls xs, draws xs s.1 s.2) := by
  induction xs generalizing i s with
  | nil => simp [consume,calls,draws]
  | cons a xs ih =>
    rw [List.length_cons] at room
    have step := spec i (by omega) s live a
    cases a with
    | none => simp [consume,step,transition,calls,draws]
    | some d =>
      rw [success_step live] at step
      simp only [consume,step,draws,calls]
      rw [ih (preserve live d) (by omega)]
      simp [Nat.add_comm,Nat.add_left_comm,Nat.add_assoc]

theorem calls_exact (xs : Draws m) : calls xs ≤ xs.length ∧
    (xs.any Option.isNone = false → calls xs = xs.length) := by
  induction xs with
  | nil => simp [calls]
  | cons a xs ih =>
    cases a with
    | none => simp [calls]
    | some d =>
      simp only [calls,List.length_cons]
      constructor
      · omega
      · simpa using ih.2

theorem sample_256 {f : Next m} (spec : StepContract f) (t : Tapes m) :
    let xs := List.ofFn t
    consume f 0 (false,zero m) xs =
      (calls xs, if xs.any Option.isNone then none
                 else some (selected false (zero m) (firstEligible xs))) ∧
    calls xs ≤ 256 ∧ (xs.any Option.isNone = false → calls xs = 256) := by
  dsimp only
  rw [consume_exact spec _ (init_live m) (by rw [Nat.zero_add,List.length_ofFn]; exact Nat.le_refl _),draws_exact,Nat.zero_add]
  exact ⟨rfl,by simpa only [List.length_ofFn] using calls_exact (List.ofFn t)⟩

#print axioms init_live
#print axioms success_step
#print axioms preserve
#print axioms consume_exact
#print axioms calls_exact
#print axioms sample_256
end Chord.C90.Loop
