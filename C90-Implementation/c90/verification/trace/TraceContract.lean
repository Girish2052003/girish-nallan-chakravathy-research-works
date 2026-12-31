import Std

/-! A relational certificate for finite traces of a dependency model.
    Masks contain register slices, flags, and fixed spill cells. The model
    deliberately leaves untracked values arbitrary on every transition. -/
namespace Chord.C90.Trace

abbrev Store := Nat → Nat

def subset (a b : Nat) : Bool := ((a &&& b) == a)

def agree (mask : Nat) (x y : Store) :=
  ∀ i, mask.testBit i = true → x i = y i

def project (mask : Nat) (x : Store) : Store :=
  fun i => if mask.testBit i then x i else 0

theorem bit_member {a b : Nat} (h : subset a b = true) {i : Nat}
    (hi : a.testBit i = true) : b.testBit i = true := by
  have t := congrArg (fun x : Nat => Nat.testBit x i) (beq_iff_eq.mp h)
  simpa [hi] using t

theorem project_same {a b : Nat} {x y : Store} (h : subset a b = true)
    (same : agree b x y) : project a x = project a y := by
  funext i
  unfold project
  split
  · rename_i e
    exact same i (bit_member h e)
  · rfl

/-- Labels are object offsets paired with their incoming facts. -/
structure Vertex where
  pc : Nat
  known : Nat

structure Arc where
  src : Vertex
  dst : Vertex
  observe : Nat
  reads : Nat
  kills : Nat
  produces : Nat
  callee : Nat
  tailTransfer : Bool

def post (a : Arc) :=
  (a.src.known ^^^ (a.src.known &&& a.kills)) ||| a.produces

def valid (a : Arc) : Bool :=
  subset a.observe a.src.known && subset a.reads a.src.known &&
    subset a.produces a.kills && subset a.dst.known (post a)

/-- The next program counter is itself part of the observable event. -/
structure Event where
  nextPC : Nat
  observations : List Nat

/-- Operators may depend on the complete fixed public environment and
    ordinary time (instruction count). The model passes only the certified
    projection of the two stores to each operator. -/
structure Public where
  sense : Nat → Nat → Store → Event
  compute : Nat → Nat → Store → Store

abbrev Hidden := Nat → Nat → Store → Store

def emit (env : Public) (t : Nat) (a : Arc) (x : Store) : Event :=
  env.sense t a.src.pc (project a.observe x)

def execute (env : Public) (hidden : Hidden) (t : Nat) (a : Arc) (x : Store) : Store :=
  fun i =>
    if a.produces.testBit i then env.compute t a.src.pc (project a.reads x) i
    else if a.kills.testBit i then hidden t a.src.pc x i
    else x i

theorem forward (env : Public) (left right : Hidden) (t : Nat) (a : Arc)
    (pass : valid a = true) (x y : Store) (same : agree a.src.known x y) :
    emit env t a x = emit env t a y ∧
    agree a.dst.known (execute env left t a x) (execute env right t a y) := by
  simp only [valid,Bool.and_eq_true] at pass
  obtain ⟨⟨⟨inputs,deps⟩,_⟩,outputs⟩ := pass
  constructor
  · unfold emit
    rw [project_same inputs same]
  · intro i bi
    have bit := bit_member outputs bi
    unfold execute
    by_cases h : a.produces.testBit i = true
    · simp only [h, if_true, project_same deps same]
    · have stay : a.src.known.testBit i = true ∧ a.kills.testBit i = false := by
        cases b : a.src.known.testBit i <;> cases k : a.kills.testBit i <;>
          simp [post,b,k,h] at bit ⊢
      simp only [if_neg h, stay.2, Bool.false_eq_true, if_false]
      exact same i stay.1

/-- One-sided execution. The path for the second state is constructed
    by the proof. A graph may contain cycles and either conditional edge. -/
inductive Runs (graph : List Arc) (env : Public) (secret : Hidden) :
    Nat → Vertex → Store → List Event → Vertex → Store → Prop where
  | halt (t : Nat) (p : Vertex) (x : Store) : Runs graph env secret t p x [] p x
  | step {t : Nat} {a : Arc} {x : Store} {rest : List Event} {last : Vertex} {z : Store}
      (mem : a ∈ graph)
      (jump : (emit env t a x).nextPC = a.dst.pc)
      (tail : Runs graph env secret (t+1) a.dst (execute env secret t a x) rest last z) :
      Runs graph env secret t a.src x (emit env t a x :: rest) last z

/-- For any finite prefix of one execution and any replacement private
    inputs, the model admits the same events and the same final vertex. -/
def Safe (graph : List Arc) : Prop :=
  ∀ (env : Public) (left right : Hidden) (t : Nat) (start : Vertex) (x y : Store)
    (trace : List Event) (last : Vertex) (z : Store),
    Runs graph env left t start x trace last z → agree start.known x y →
      ∃ w, Runs graph env right t start y trace last w ∧ agree last.known z w

theorem certificate {graph : List Arc} (checked : graph.all valid = true) :
    Safe graph := by
  intro env left right t start x y trace last z run same
  induction run generalizing y with
  | halt t p x => exact ⟨y,.halt t p y,same⟩
  | @step t a x rest last z mem jump _ ih =>
    obtain ⟨eq,next⟩ := forward env left right t a (List.all_eq_true.mp checked a mem) x y same
    obtain ⟨w,run,final⟩ := ih _ next
    rw [eq] at jump ⊢
    exact ⟨w,.step mem jump run,final⟩

#print axioms bit_member
#print axioms project_same
#print axioms forward
#print axioms certificate
end Chord.C90.Trace
