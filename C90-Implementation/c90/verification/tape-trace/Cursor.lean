/- Relational model for a prefilled cursor. Bytes copied from the provider
   are deliberately absent from the observations. No payload equality
   is required. The C and ABI hypotheses are specified in README.md. -/
namespace ChordTape

-- Zero flag after SHR RDX,56 in the inline length guard.
theorem shiftGuard (x : Nat) :
    x / 72057594037927936 = 0 ↔ x * 256 ≤ 18446744073709551615 := by omega

theorem doubleGuard (x : Nat) :
    x < 9223372036854775808 ↔ x * 2 ≤ 18446744073709551615 := by omega

structure Cursor where
  pos : Nat
  left : Nat
  width : Nat
  deriving DecidableEq

structure Event where
  request : Nat
  range : Option (Nat × Nat)
  deriving DecidableEq

def read (c : Cursor) (n : Nat) : Cursor × Event :=
  if n ≠ 0 ∧ n = c.width ∧ n ≤ c.left then
    (⟨c.pos+n, c.left-n, c.width⟩, ⟨n,some (c.pos,c.pos+n)⟩)
  else (c, ⟨n,none⟩)

def trace (c : Cursor) : List Nat → Cursor × List Event
  | [] => (c,[])
  | n::ns =>
    let r := read c n
    let tail := trace r.1 ns
    (tail.1, r.2 :: tail.2)

theorem readBounds (c : Cursor) (n : Nat) :
    (read c n).1.pos + (read c n).1.left = c.pos + c.left ∧
    c.pos ≤ (read c n).1.pos ∧ (read c n).1.width = c.width ∧
    ((read c n).2.range = none → (read c n).1 = c) := by
  unfold read
  split
  · simp only [reduceCtorEq, false_implies, and_true]
    omega
  · simp

theorem traceBounds (c : Cursor) (ns : List Nat) :
    (trace c ns).1.pos + (trace c ns).1.left = c.pos + c.left ∧
    c.pos ≤ (trace c ns).1.pos ∧ (trace c ns).1.width = c.width ∧
    (trace c ns).2.length = ns.length := by
  induction ns generalizing c with
  | nil => simp [trace]
  | cons n ns ih =>
      have h := readBounds c n
      have g := ih (read c n).1
      simp only [trace, List.length_cons]
      exact ⟨g.1.trans h.1, Nat.le_trans h.2.1 g.2.1, g.2.2.1.trans h.2.2.1,
        congrArg Nat.succ g.2.2.2⟩

def intervals (a w : Nat) : Nat → List Event
  | 0 => []
  | k+1 => ⟨w, some (a,a+w)⟩ :: intervals (a+w) w k

theorem fullSchedule (start width k : Nat) (hw : 0 < width) :
    trace ⟨start, k*width, width⟩ (List.replicate k width) =
      (⟨start+k*width,0,width⟩, intervals start width k) := by
  induction k generalizing start with
  | zero => simp [trace, intervals]
  | succ k ih =>
      have t : read ⟨start,(k+1)*width,width⟩ width =
          (⟨start+width,k*width,width⟩,⟨width,some (start,start+width)⟩) := by
        simp [read, Nat.succ_mul, Nat.ne_of_gt hw]
      rw [List.replicate_succ, trace, t]
      simp only [ih, intervals, Nat.succ_mul]
      congr 2
      omega

-- The two invocations can use different contents, including on early exits.
-- Equal public requests suffice even for irregular lengths and failed reads.
def runWith (payload : Nat → Nat) (c : Cursor) (ns : List Nat) :=
  let r := trace c ns
  (r, fun i => if c.pos ≤ i ∧ i < r.1.pos then payload i else 0)

theorem equalObservations (p q : Nat → Nat) (c : Cursor) (ns : List Nat) :
    (runWith p c ns).1 = (runWith q c ns).1 := rfl

theorem complete (p : Nat → Nat) (a w k i : Nat) (hw : 0 < w)
    (lo : a ≤ i) (hi : i < a+k*w) :
    (runWith p ⟨a,k*w,w⟩ (List.replicate k w)).2 i = p i ∧
    (runWith p ⟨a,k*w,w⟩ (List.replicate k w)).1.1.left = 0 := by
  simp [runWith, fullSchedule _ _ _ hw, lo, hi]

#print axioms shiftGuard
#print axioms doubleGuard
#print axioms readBounds
#print axioms traceBounds
#print axioms fullSchedule
#print axioms equalObservations
#print axioms complete
end ChordTape
