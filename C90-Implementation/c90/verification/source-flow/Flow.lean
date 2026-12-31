/- A relational semantics for dependency traces. A cell number with odd
   parity can differ. The next control point after an observation can be
   any deterministic function of the emitted value. Other control edges
   are fixed. Values and observations are arbitrary functions of all the
   declared inputs of an instruction. -/
namespace ChordFlow

abbrev Memory := Nat → Nat
def publicCell (i : Nat) : Bool := i % 2 == 0
def Agree (x y : Memory) : Prop := ∀ i, publicCell i = true → x i = y i

structure Rule where
  dst : Nat
  src : List Nat

-- Zero, a public cell, is also the destination used for an observation.
def Rule.valid (r : Rule) : Bool := !publicCell r.dst || r.src.all publicCell
def valid (book : List Rule) : Bool := book.all Rule.valid

inductive Instr where
  | halt
  | put (dst : Nat) (src : List Nat) (f : List Nat → Nat) (next : Nat)
  | emit (src : List Nat) (f : List Nat → Nat) (next : Nat → Nat)

def permits (book : List Rule) : Instr → Prop
  | .halt => True
  | .put d s _ _ => Rule.mk d s ∈ book
  | .emit s _ _ => Rule.mk 0 s ∈ book

def storeAt (x : Memory) (d v : Nat) : Memory := fun i => if i = d then v else x i

structure Result where
  pc : Nat
  state : Memory
  log : List Nat

def run (prog : Nat → Instr) : Nat → Nat → Memory → Result
  | 0, pc, x => ⟨pc, x, []⟩
  | n+1, pc, x =>
    match prog pc with
    | .halt => ⟨pc, x, []⟩
    | .put d s f next => run prog n next (storeAt x d (f (s.map x)))
    | .emit s f next =>
        let e := f (s.map x)
        let r := run prog n (next e) x
        { r with log := e :: r.log }

theorem publicInputs {book : List Rule} (ok : valid book = true)
    {x y : Memory} (h : Agree x y) {d : Nat} {s : List Nat}
    (mem : Rule.mk d s ∈ book) (low : publicCell d = true) :
    s.map x = s.map y := by
  have v := List.all_eq_true.mp ok _ mem
  simp only [Rule.valid, low, Bool.not_true, Bool.false_or] at v
  exact List.map_congr_left (fun i hi => h i (List.all_eq_true.mp v i hi))

theorem putPreserves {book : List Rule} (ok : valid book = true)
    {x y : Memory} (h : Agree x y) {d : Nat} {s : List Nat}
    (mem : Rule.mk d s ∈ book) (f : List Nat → Nat) :
    Agree (storeAt x d (f (s.map x))) (storeAt y d (f (s.map y))) := by
  intro i low
  by_cases e : i = d
  · subst i
    rw [publicInputs ok h mem low]
    simp [storeAt]
  · simp [storeAt, e, h i low]

def Same (a b : Result) : Prop :=
  a.pc = b.pc ∧ a.log = b.log ∧ Agree a.state b.state

-- Applies to every finite prefix, including partial runs and loop prefixes.
theorem sound {book : List Rule} (ok : valid book = true)
    (prog : Nat → Instr) (uses : ∀ i, permits book (prog i))
    (fuel pc : Nat) (x y : Memory) (h : Agree x y) :
    Same (run prog fuel pc x) (run prog fuel pc y) := by
  induction fuel generalizing pc x y with
  | zero => exact ⟨rfl, rfl, h⟩
  | succ n ih =>
    have step := uses pc
    cases e : prog pc with
    | halt => simp only [run, e]; exact ⟨rfl, rfl, h⟩
    | put d s f next =>
      rw [e] at step
      simp only [run, e]
      exact ih next _ _ (putPreserves ok h step f)
    | emit s f next =>
      rw [e] at step
      have es := publicInputs ok h (d := 0) (s := s) step rfl
      simp only [run, e, es]
      obtain ⟨p, t, a⟩ := ih (next (f (s.map y))) x y h
      exact ⟨p, congrArg (List.cons _) t, a⟩

-- A concrete interpreter for indexed graph rows. A site may instantiate
-- its own deterministic evaluation and its own control successors. Only
-- an observation may branch. Missing rows stop, including HALT labels.
def program (book : List Rule) (site : Nat → Nat) (eval : Nat → List Nat → Nat)
    (next : Nat → Nat → Nat) (pc : Nat) : Instr :=
  match book[site pc]? with
  | none => .halt
  | some r =>
    if r.dst = 0 then .emit r.src (eval pc) (next pc)
    else .put r.dst r.src (eval pc) (next pc 0)

theorem member (book : List Rule) (site : Nat → Nat) (eval : Nat → List Nat → Nat)
    (next : Nat → Nat → Nat) (pc : Nat) :
    permits book (program book site eval next pc) := by
  unfold program
  cases h : book[site pc]? with
  | none => exact True.intro
  | some r =>
    have mem : r ∈ book := List.mem_of_getElem? h
    cases r with
    | mk d s =>
      by_cases zero : d = 0
      · subst d
        simpa [permits] using mem
      · simpa [permits, zero] using mem

theorem indexedSound {book : List Rule} (ok : valid book = true)
    (site : Nat → Nat) (eval : Nat → List Nat → Nat) (next : Nat → Nat → Nat)
    (fuel pc : Nat) (x y : Memory) (h : Agree x y) :
    Same (run (program book site eval next) fuel pc x)
         (run (program book site eval next) fuel pc y) :=
  sound ok _ (member book site eval next) fuel pc x y h

theorem join {a b : List Rule} (x : valid a = true) (y : valid b = true) :
    valid (a ++ b) = true := by
  simp [valid, List.all_append, show a.all Rule.valid = true from x,
    show b.all Rule.valid = true from y]

-- Failure flags are public. Successful draws can have different found bits.
def drawCode (failed : Bool) (found : Bool) : Int :=
  if failed then -2 else if found then 1 else 0

theorem projectedFailure (failed l r : Bool) :
    ((drawCode failed l = -2) ↔ (drawCode failed r = -2)) ∧
    ((drawCode failed l = -2) ↔ failed = true) := by
  cases failed <;> cases l <;> cases r <;> decide

#print axioms publicInputs
#print axioms putPreserves
#print axioms sound
#print axioms member
#print axioms indexedSound
#print axioms join
#print axioms projectedFailure
end ChordFlow
