import ActionRun

/-! ch_act guard, residual scan and failure clearing. The complete value
    theorem concerns canonical coefficients. The out-of-range branch is
    kept separate because invalid inputs are outside the field contracts. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords Chord.C90.Schedule

variable {h n bits : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {Γ : Type} [AddCommGroup Γ] {A : Digits} {a : R h} {v : ℕ}

def status (rem : Fin n → ℤ) (ok : Bool) :=
  (List.finRange n).foldl (fun b i => b && decide (rem i = 0)) ok

theorem scan_zero (rem : Fin n → ℤ) (ok : Bool) :
    status rem ok = true ↔ ok ∧ ∀ i, rem i = 0 := by
  suffices ∀ is : List (Fin n), ∀ b : Bool,
      is.foldl (fun b i => b && decide (rem i = 0)) b = true ↔
      b ∧ ∀ i ∈ is, rem i = 0 by
    simpa [status] using this (List.finRange n) ok
  intro is
  induction is with
  | nil => simp
  | cons i is ih =>
    intro b
    rw [List.foldl_cons,ih]
    simp [and_assoc]

def inRange (c : FieldCtx h) (A : Digits) :=
  decide (lt c A (padded c.cap c.ps) = 1)

theorem input_guard (w : Words c A v) : inRange c A = decide (v < 2*h+1) := by
  have p := words_pad (c:=c) c.hp c.len c.pm
  rw [inRange,words_lt w p]
  split <;> simp_all

structure Returned where
  out : Digits
  ok : Bool

def finishAction (c : FieldCtx h) (entry : Bool) (b : Batch n) : Returned :=
  let ok := status b.rem (entry && b.ok)
  ⟨padded c.cap (pick c b.current (cleared c) (!ok)),ok⟩

theorem reject_entry (c : FieldCtx h) (b : Batch n) :
    (finishAction c false b).ok = false := by
  apply Bool.eq_false_iff.mpr
  rw [finishAction]
  simp [scan_zero]

theorem output_exact (u : ULong c) {b : Batch n} (ra : Represents c b.current a) (ok : Bool) :
    let out := finishAction c ok b
    out.out = padded c.cap (if out.ok then encodedArray c a else cleared c) := by
  have same := mont_unique ra (encoded_witness c a)
  simp only [finishAction,pick_eq u ra (cleared_exact c)]
  cases status b.rem (ok && b.ok) <;> simp [same]

def action (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (input : Digits)
    (rem : Fin qs.length → ℤ) : Option Returned :=
  if qs.length = 0 ∨ 131 < qs.length then none else
    let out := actual c qs feed (input.take c.n) rem
    some (finishAction c (inRange c input) out)

theorem reject_context (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (input : Digits)
    (rem : Fin qs.length → ℤ) (bad : qs.length = 0 ∨ 131 < qs.length) :
    action c qs feed input rem = none := by rw [action,if_pos bad]

theorem reject_range (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (w : Words c A v)
    (rem : Fin qs.length → ℤ) (bad : 2*h+1 ≤ v) :
    ∀ result, action c qs feed A rem = some result → result.ok = false := by
  intro result e
  rw [action] at e
  split at e
  · contradiction
  · rw [← Option.some.inj e,input_guard w,decide_eq_false (not_lt.mpr bad)]
    exact reject_entry c _

variable [Fact (2*h+1).Prime]

def Verified (c : FieldCtx h) (degree : Fin n → Γ) (st : State Γ n) (b : Batch n)
    (model : Projective.Run h n Γ) (out : Returned) :=
  Same c b model ∧ b.ok = true ∧ b.trace.map Prod.fst = (schedule n).flatten ∧
  model.state = b.trace.foldl (advance degree) st ∧
  (∀ i, (b.rem i).natAbs = (st.2 i).natAbs - ready i b.trace) ∧
  (out.ok = true ↔ ∀ i, (st.2 i).natAbs ≤ ready i b.trace) ∧
  (out.ok = true ↔ close model.state model.ok = some (total degree st)) ∧
  out.out = padded c.cap (if out.ok then encodedArray c model.final else cleared c)

theorem result_exact (u : ULong c) (degree : Fin n → Γ) (bits : ℕ)
    (ps : List (Projective.Plan n)) (a : R h) (st : State Γ n) (rng : InRange st)
    (b : Batch n) (link : Same c b (Projective.run degree bits (invBits c) ps a st))
    (ix : Projective.indices ps = (schedule n).flatten) :
    Verified c degree st b (Projective.run degree bits (invBits c) ps a st)
      (finishAction c true b) := by
  let m := Projective.run degree bits (invBits c) ps a st
  have facts := Projective.run_ok degree bits (invBits c) ps a st
  have success := link.2.2.2.trans facts.1
  have state : m.state = b.trace.foldl (advance degree) st := by
    rw [link.2.2.1]
    exact facts.2.1
  have rem (i : Fin n) : (b.rem i).natAbs = (st.2 i).natAbs - ready i b.trace := by
    rw [link.2.1]
    change (m.state.2 i).natAbs = _
    rw [state]
    exact residual degree _ st rng i
  have ok : (finishAction c true b).ok = true ↔ ∀ i, (st.2 i).natAbs ≤ ready i b.trace := by
    simp only [finishAction,scan_zero,success,Bool.and_self,true_and]
    exact forall_congr' (fun i => by have := rem i; omega)
  refine ⟨link,success,?_,state,rem,ok,?_,output_exact u link.1 true⟩
  · rw [link.2.2.1]
    exact facts.2.2.trans ix
  · rw [ok,link.2.2.1]
    exact (Projective.finish_iff degree bits (invBits c) ps a st rng).symm

/-- All signed input vectors in range and every source of correctly
    sized digest bytes. The ghost group records the requested updates.
    No identification of curve outputs with a class group is used. -/
theorem ch_act_exact (ctx : Context c qs bits) (degree : Fin qs.length → Γ) (feed : Feed bits)
    (w : Words c A v) (small : v < 2*h+1) {st : State Γ qs.length} (rng : InRange st) :
    let b := actual c qs feed (A.take c.n) st.2
    let ps := history c qs feed (A.take c.n) st.2
    ∃ out, action c qs feed A st.2 = some out ∧
      Verified c degree st b (Projective.run degree bits (invBits c) ps (decode c v) st) out := by
  have ra := (canonical_input w small).2
  have linked := all_rounds ctx degree feed ra rng
  have ix := plans_indices c qs feed (schedule qs.length) 0 (A.take c.n) st.2
  have size := ctx.size
  have guard : ¬(qs.length = 0 ∨ 131 < qs.length) := by omega
  rw [action,if_neg guard,input_guard w,decide_eq_true small]
  exact ⟨_,rfl,result_exact ctx.ulong degree bits _ _ _ rng _ linked ix⟩

#print axioms scan_zero
#print axioms input_guard
#print axioms reject_entry
#print axioms output_exact
#print axioms reject_context
#print axioms reject_range
#print axioms result_exact
#print axioms ch_act_exact
end Chord.ActionLinks
