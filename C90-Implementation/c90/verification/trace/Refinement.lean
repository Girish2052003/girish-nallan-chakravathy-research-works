import TraceContract

/-! Conditional bridge to arbitrary instrumented transition systems.
    State may include hidden memory, history and an instruction decoder.
    The local representation obligations do not presuppose equal traces. -/
namespace Chord.C90.Trace

structure Machine (σ : Type) where
  pc : σ → Nat
  view : σ → Store
  next : Nat → σ → σ
  sample : Nat → σ → List Nat
  admissible : Nat → σ → Prop

variable {σ τ : Type}

def Machine.event (m : Machine σ) (t : Nat) (x : σ) : Event :=
  ⟨m.pc (m.next t x), m.sample t x⟩

def Machine.record (m : Machine σ) : Nat → Nat → σ → List Event
  | 0, _, _ => []
  | n+1, t, x => m.event t x :: m.record n (t+1) (m.next t x)

/-- A local constraint on one system at a time. Outputs marked private
    by a kill without a production have no value obligation. -/
def Models (m : Machine σ) (graph : List Arc) (env : Public) :=
  ∀ (t : Nat) (a : Arc) (x : σ),
    a ∈ graph → m.admissible t x → m.pc x = a.src.pc →
    m.event t x = emit env t a (m.view x) ∧
    ((m.event t x).nextPC = a.dst.pc →
      m.admissible (t+1) (m.next t x) ∧
      (∀ i, a.produces.testBit i = true →
        m.view (m.next t x) i = env.compute t a.src.pc (project a.reads (m.view x)) i) ∧
      (∀ i, a.kills.testBit i = false → m.view (m.next t x) i = m.view x i))

/-- Only the left execution needs an explicit path through the certificate. -/
inductive Follows (m : Machine σ) (graph : List Arc) : Nat → Vertex → σ → Nat → Prop
  | stop (t : Nat) (p : Vertex) (x : σ) : Follows m graph t p x 0
  | go {t n : Nat} {a : Arc} {x : σ}
      (mem : a ∈ graph) (jump : (m.event t x).nextPC = a.dst.pc)
      (rest : Follows m graph (t+1) a.dst (m.next t x) n) :
      Follows m graph t a.src x (n+1)

theorem projection_follows {a : Arc} {x z : Store} {env : Public} {t : Nat}
    (pass : valid a = true)
    (computed : ∀ i, a.produces.testBit i = true →
       z i = env.compute t a.src.pc (project a.reads x) i)
    (preserved : ∀ i, a.kills.testBit i = false → z i = x i) :
    agree a.dst.known z (execute env (fun _ _ => id) t a x) := by
  simp only [valid,Bool.and_eq_true] at pass
  intro i known
  have bit := bit_member pass.2 known
  unfold execute
  by_cases prod : a.produces.testBit i = true
  · rw [if_pos prod,computed i prod]
  · have stay : a.kills.testBit i = false := by
      cases b : a.src.known.testBit i <;> cases k : a.kills.testBit i <;>
        simp [post,b,k,prod] at bit ⊢
    rw [if_neg prod,preserved i stay]
    simp [stay]

def Compares (graph : List Arc) :=
  ∀ {α β : Type} (m : Machine α) (r : Machine β) (env : Public),
    Models m graph env → Models r graph env →
    ∀ (t n : Nat) (p : Vertex) (x : α) (y : β),
      Follows m graph t p x n →
      m.admissible t x → r.admissible t y →
      m.pc x = p.pc → r.pc y = p.pc → agree p.known (m.view x) (r.view y) →
      m.record n t x = r.record n t y

theorem concrete_trace {graph : List Arc} (checked : graph.all valid = true) :
    Compares graph := by
  intro α β m r env left right t n p x y path
  induction path generalizing y with
  | stop => intros; rfl
  | @go t n a x mem jump _ ih =>
    intro xm yr xp yp same
    have pass := List.all_eq_true.mp checked a mem
    obtain ⟨le,lc⟩ := left t a x mem xm xp
    obtain ⟨re,rc⟩ := right t a y mem yr yp
    obtain ⟨emitted,post⟩ :=
      forward env (fun _ _ => id) (fun _ _ => id) t a pass _ _ same
    have head := le.trans (emitted.trans re.symm)
    have branch : (r.event t y).nextPC = a.dst.pc := head ▸ jump
    obtain ⟨lx,lp,ls⟩ := lc jump
    obtain ⟨ry,rp,rs⟩ := rc branch
    have l := projection_follows pass lp ls
    have h := projection_follows pass rp rs
    rw [Machine.record,Machine.record,head]
    congr 1
    exact ih _ lx ry jump branch (fun i b => (l i b).trans ((post i b).trans (h i b).symm))

theorem checked_trace {graph : List Arc} (checked : graph.all valid = true) :
    Safe graph ∧ Compares graph := ⟨certificate checked,concrete_trace checked⟩

theorem checked_append {x y : List Arc} (h : x.all valid = true) (k : y.all valid = true) :
    (x++y).all valid = true := by
  rw [List.all_append,h,k]
  rfl

#print axioms checked_append
#print axioms projection_follows
#print axioms concrete_trace
#print axioms checked_trace
end Chord.C90.Trace
