import ActionBatch
import IndexPlan

/-! Composition over all public chunks. The digest source sees the
    current batch number and active coefficient digits. Trace and plans
    are ghost data. The digit computation never reads either of them. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords Chord.C90.Schedule Chord.C90.Montgomery
open Chord.Projective (Plan)

variable {h bits n : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {Γ : Type} [AddCommGroup Γ] {A : Digits} {a : R h}
variable {st : State Γ qs.length}

abbrev Feed (bits : ℕ) := ℕ → Digits → Digest bits
abbrev Order (n : ℕ) := List (List (Fin n))

def join (b rest : Batch n) : Batch n :=
  ⟨rest.current,rest.rem,b.trace ++ rest.trace,b.ok && rest.ok⟩

def drive (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) :
    Order qs.length → ℕ → Digits → (Fin qs.length → ℤ) → Batch qs.length
  | [], _, A, rem => ⟨A,rem,[],true⟩
  | is::more, i, A, rem =>
    let b := batch c qs is (feed i A).bytes A rem
    join b (drive c qs feed more (i+1) b.current b.rem)

variable [Fact (2*h+1).Prime]

def plans (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) :
    Order qs.length → ℕ → Digits → (Fin qs.length → ℤ) → List (Plan qs.length)
  | [], _, _, _ => []
  | is::more, i, A, rem =>
    let b := batch c qs is (feed i A).bytes A rem
    plan h qs (feed i A) (decode c (number c.B A)) is ::
      plans c qs feed more (i+1) b.current b.rem

theorem plans_indices (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits)
    (ord : Order qs.length) (i : ℕ) (A : Digits) (rem : Fin qs.length → ℤ) :
    Projective.indices (plans c qs feed ord i A rem) = ord.flatten := by
  induction ord generalizing i A rem with
  | nil => rfl
  | cons is more ih =>
    rw [plans,Projective.indices,List.flatMap_cons,List.flatten_cons]
    unfold Projective.indices at ih
    simp only [plan,indices_exact,ih]

def Same (c : FieldCtx h) (b : Batch n) (r : Projective.Run h n Γ) :=
  Represents c b.current r.final ∧ b.rem = r.state.2 ∧ b.trace = r.trace ∧ b.ok = r.ok

def continued (x : Projective.Walk h n Γ) (r : Projective.Run h n Γ) :
    Projective.Run h n Γ :=
  ⟨r.final,r.state,x.trace ++ r.trace, decide (x.frame.f.2 ≠ 0) && r.ok⟩

omit [AddCommGroup Γ] in
theorem join_exact {b more : Batch n} {x : Projective.Walk h n Γ}
    {r : Projective.Run h n Γ} (first : Agrees c b x) (rest : Same c more r) :
    Same c (join b more) (continued x r) := by
  refine ⟨rest.1,rest.2.1,?_,?_⟩
  · simp only [join,continued,first.2.2.1,rest.2.2.1]
  · simp only [join,continued,first.2.2.2,rest.2.2.2]

theorem run_cons (degree : Fin n → Γ) (bits : ℕ) (pow : List Bool) (p : Plan n)
    (ps : List (Plan n)) (a : R h) (st : State Γ n) :
    Projective.run degree bits pow (p::ps) a st =
    let x := eventRun degree bits p a st
    continued x (Projective.run degree bits pow ps (Projective.normalize x.frame.f pow) x.state) :=
  rfl

theorem drive_exact (ctx : Context c qs bits) (degree : Fin qs.length → Γ)
    (feed : Feed bits) (ord : Order qs.length) (bounded : ∀ is ∈ ord, InBounds is)
    (i : ℕ) (ra : Represents c A a) (rng : InRange st) :
    Same c (drive c qs feed ord i A st.2)
      (Projective.run degree bits (invBits c) (plans c qs feed ord i A st.2) a st) := by
  induction ord generalizing i A a st with
  | nil => exact ⟨ra,rfl,rfl,rfl⟩
  | cons is more ih =>
    have work := batch_exact ctx degree (bounded is List.mem_cons_self) (feed i A) ra rng
    rw [drive,plans]
    simp only [decode_unique ra]
    generalize batch c qs is (feed i A).bytes A st.2 = b at work ⊢
    generalize plan h qs (feed i A) a is = p at work ⊢
    have stable := batch_invariant degree bits p a rng
    have rest := ih (fun j hj => bounded j (List.mem_cons_of_mem _ hj)) (i+1) work.1 stable.2
    rw [run_cons]
    simp only [work.2.1]
    exact join_exact work rest

def actual (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (A : Digits)
    (rem : Fin qs.length → ℤ) := drive c qs feed (schedule qs.length) 0 A rem

def history (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (A : Digits)
    (rem : Fin qs.length → ℤ) := plans c qs feed (schedule qs.length) 0 A rem

theorem all_rounds (ctx : Context c qs bits) (degree : Fin qs.length → Γ) (feed : Feed bits)
    (ra : Represents c A a) (rng : InRange st) :
    Same c (actual c qs feed A st.2)
      (Projective.run degree bits (invBits c) (history c qs feed A st.2) a st) :=
  drive_exact ctx degree feed _ (fun _ m => schedule_bounds m) 0 ra rng

#print axioms plans_indices
#print axioms join_exact
#print axioms run_cons
#print axioms drive_exact
#print axioms all_rounds
end Chord.ActionLinks
