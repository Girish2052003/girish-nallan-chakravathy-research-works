import ActionVisits
import FinishCurve
import Orientation
import PointParam
import Mathlib.Data.List.FinRange

/-! Composition through one complete batch of ch_act, from the supplied
    hash output to the decoded next coefficient and residual array.
    Finite indices are into the initialized public degree list. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords Chord.C90.Schedule
open Chord.Projective (Frame Visit Plan)
open Chord.ActionLinks.Source (Triple)

variable {h bits n : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {Γ : Type} [AddCommGroup Γ] {is : List (Fin qs.length)}
variable {A : Digits} {a : R h}

structure Context (c : FieldCtx h) (qs : List ℕ) (bits : ℕ) : Prop where
  ulong : ULong c
  profile : Carriers.Profile (2*h+1) bits
  shape : Shape c bits
  fac : Factors c qs
  size : 0 < qs.length ∧ qs.length ≤ 131

theorem parameters (u : ULong c) (cert : Supported qs c bits) (large : 4 ≤ bits) :
    Context c qs bits := by
  have fac := factors c cert.modulus_eq cert.numeric.numeric cert.numeric.size
  obtain ⟨j,e,low,hi⟩ := cert.size.1
  have even : 2^j % 2 = 0 := by
    cases j with
    | zero => omega
    | succ i => rw [Nat.pow_succ,Nat.mul_mod_left]
  have base : 4 ≤ 2^j := Nat.pow_le_pow_right (by decide : 0<2) (by omega : 2 ≤ j)
  have prof : Carriers.Profile (2*h+1) bits :=
    ⟨cert.prime,c.spec.layout.2.2.2.2.1,by omega,by rw [e,Nat.add_sub_cancel]; omega,
      by rw [e]; exact hi⟩
  exact ⟨u,prof,cert.size,fac,cert.numeric.size.1,cert.numeric.size.2.1⟩

theorem degree_ok (ctx : Context c qs bits) (i : Fin qs.length) :
    ValidDegree c (qs.get i) := by
  have mem := List.get_mem qs i
  exact ⟨(ctx.fac.digits _ mem).2,(ctx.fac.primes.2 _ mem).2⟩

def InBounds {n : ℕ} (is : List (Fin n)) := is.Sublist (List.finRange n)

theorem ready_indices (ctx : Context c qs bits) (bounds : InBounds is) :
    Ready c (is.map qs.get) := by
  have incl := List.Sublist.map qs.get bounds
  rw [List.finRange_map_get] at incl
  exact sub_ready ctx.fac incl

variable [Fact (2*h+1).Prime]

def plan (h : ℕ) [Fact (2*h+1).Prime] (qs : List ℕ) (x : Digest bits) (a : R h)
    (is : List (Fin qs.length)) : Plan qs.length :=
  let cof := cofactor h (is.map qs.get)
  ⟨x.raw,orientation a (Carriers.param (2*h+1) bits x.raw),
   Abscissa.Words.tail cof,Abscissa.parity cof,sequence qs.get is⟩

def prepareFrame (bits : ℕ) (a : R h) (p : Plan n) :=
  let r := Carriers.param (2*h+1) bits p.raw
  Projective.prepare (Projective.carriersFrame a r p.swap) p.tail p.odd

def inner (c : FieldCtx h) (qs : List ℕ) (is : List (Fin qs.length))
    (bs A : Digits) (rem : Fin qs.length → ℤ) :=
  let k := initialized c
  let start := carriers k qs A (parameter c qs bs)
  let nums := numbers c qs (is.map qs.get)
  let first := prepare k start nums.2
  walk k qs.get is nums.1 first rem

def eventRun (degree : Fin n → Γ) (bits : ℕ) (p : Plan n) (a : R h) (s : State Γ n) :=
  Projective.execute degree p.visits (prepareFrame bits a p) s

theorem inner_exact (ctx : Context c qs bits) (degree : Fin qs.length → Γ)
    (bounds : InBounds is) (x : Digest bits) (ra : Represents c A a)
    {st : State Γ qs.length} (rng : InRange st) :
    Matched c (inner c qs is x.bytes A st.2) (eventRun degree bits (plan h qs x a is) a st) := by
  let k := initialized c
  have rp := param_exact ctx.ulong ctx.fac ctx.shape ctx.profile x
  have range := Carriers.parameter_range ctx.profile x.raw
  have seed := carriers_exact k ctx.ulong ctx.fac ra rp range.1 range.2
  have nums := numbers_exact ctx.fac (ready_indices ctx bounds)
  have first := prepare_exact k seed nums.2.1 nums.2.2
  exact walk_exact degree k ctx.ulong (degree_ok ctx) nums.1 first rng

structure Batch (n : ℕ) where
  current : Digits
  rem : Fin n → ℤ
  trace : Trace n
  ok : Bool

def finishBatch (c : FieldCtx h) (w : Walk n) : Batch n :=
  let out := finishCurve (initialized c) w.frame.f
  ⟨out.1,w.rem,w.trace,out.2⟩

def batch (c : FieldCtx h) (qs : List ℕ) (is : List (Fin qs.length)) (bs A : Digits)
    (rem : Fin qs.length → ℤ) := finishBatch c (inner c qs is bs A rem)

def Agrees (c : FieldCtx h) (b : Batch n) (x : Projective.Walk h n Γ) :=
  Represents c b.current (Projective.normalize x.frame.f (invBits c)) ∧
  b.rem = x.state.2 ∧ b.trace = x.trace ∧ b.ok = decide (x.frame.f.2 ≠ 0)

omit [AddCommGroup Γ] in
theorem final_step {w : Walk n} {x : Projective.Walk h n Γ} (m : Matched c w x) :
    Agrees c (finishBatch c w) x := by
  have endStep := finish_exact (initialized c) m.1.1
  simp only [Agrees,finishBatch]
  generalize finishCurve (initialized c) w.frame.f = out at endStep ⊢
  exact ⟨endStep.1,m.2.1,m.2.2,endStep.2⟩

theorem batch_exact (ctx : Context c qs bits) (degree : Fin qs.length → Γ)
    (bounds : InBounds is) (x : Digest bits) (ra : Represents c A a)
    {st : State Γ qs.length} (rng : InRange st) :
    Agrees c (batch c qs is x.bytes A st.2)
      (eventRun degree bits (plan h qs x a is) a st) :=
  final_step (inner_exact ctx degree bounds x ra rng)

theorem batch_invariant (degree : Fin n → Γ) (bits : ℕ) (p : Plan n) (a : R h)
    {st : State Γ n} (rng : InRange st) :
    let r := eventRun degree bits p a st
    r.frame.f.2 ≠ 0 ∧ InRange r.state := by
  have d : (prepareFrame bits a p).f.2 ≠ 0 := one_ne_zero
  have good := Projective.execute_ok degree p.visits _ st d
  dsimp only [eventRun]
  rw [good.2.1]
  exact ⟨good.1,(trace_spec degree _ _ rng).2⟩

#print axioms parameters
#print axioms degree_ok
#print axioms ready_indices
#print axioms inner_exact
#print axioms final_step
#print axioms batch_exact
#print axioms batch_invariant
end Chord.ActionLinks
