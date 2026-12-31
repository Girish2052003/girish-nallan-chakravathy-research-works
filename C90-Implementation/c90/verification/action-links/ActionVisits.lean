import Slot
import ActionFactors

/-! Composition over the private in-place suffix divisions, reusing the
    frame and signed schedule semantics. Each live index has an explicit
    update. The trace is an observation in the proof. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords Chord.C90.Schedule
open Chord.Projective (Frame Visit readyBit)
open Chord.ActionLinks.Source (Triple)

variable {h n : ℕ} {c : FieldCtx h} {Γ : Type} [AddCommGroup Γ]
variable {A : Triple} {s : Frame (R h)} {xs : Digits} {a : ℕ}
variable {d : Fin n → ℕ} {i : Fin n} {is : List (Fin n)}

def prepare (k : Constants c) (A : Triple) (cof : Digits) : Triple :=
  ⟨A.f, (privateMultiple k A.f A.left cof).1, (privateMultiple k A.f A.right cof).1⟩

def sequence (d : Fin n → ℕ) : List (Fin n) → List (Fin n × Visit)
  | [] => []
  | i::is => (i,visit (is.map d).prod (d i) 0)::sequence d is

theorem indices_exact (d : Fin n → ℕ) (is : List (Fin n)) :
    (sequence d is).map Prod.fst = is := by
  induction is <;> simp [sequence, *]

def store (rem : Fin n → ℤ) (i : Fin n) (e : ℤ) : Fin n → ℤ :=
  fun j => if i=j then e else rem j

theorem store_exact (degree : Fin n → Γ) (st : State Γ n) (i : Fin n) (b : Bool)
    {e : ℤ} (eq : e = st.2 i - delta (st.2 i) b) :
    store st.2 i e = (advance degree st (i,b)).2 := by
  funext j
  by_cases same : i = j
  · subst j
    simp [store,advance,eq]
  · simp [store,advance,same]

theorem positive (valid : ∀ i, ValidDegree c (d i)) (is : List (Fin n)) :
    0 < (is.map d).prod := by
  induction is with
  | nil => simp
  | cons i is ih =>
    have odd := (valid i).odd
    exact Nat.mul_pos (by omega : 0 < d i) ih

structure Walk (n : ℕ) where
  frame : Triple
  rem : Fin n → ℤ
  trace : Trace n

def walk (k : Constants c) (d : Fin n → ℕ) :
    List (Fin n) → Digits → Triple → (Fin n → ℤ) → Walk n
  | [], _, A, rem => ⟨A,rem,[]⟩
  | i::is, xs, A, rem =>
    let tail := divideBy c xs (d i)
    let out := slot k A tail (d i) (rem i)
    let more := walk k d is tail out.frame (store rem i out.rem)
    {more with trace := (i,out.ready)::more.trace}

variable [Fact (2*h+1).Prime]

theorem prepare_exact (k : Constants c) (m : Models c A s) (w : Words c xs a)
    (pos : 0 < a) :
    Models c (prepare k A xs)
      (Projective.prepare s (Abscissa.Words.tail a) (Abscissa.parity a)) :=
  ⟨m.1,(ladder_exact k m.1 m.2.1 w pos).1,(ladder_exact k m.1 m.2.2 w pos).1⟩

def Matched (c : FieldCtx h) (out : Walk n) (x : Projective.Walk h n Γ) :=
  Models c out.frame x.frame ∧ out.rem = x.state.2 ∧ out.trace = x.trace

theorem walk_exact (degree : Fin n → Γ) (k : Constants c) (u : ULong c)
    (valid : ∀ i, ValidDegree c (d i)) (w : Words c xs (is.map d).prod)
    (m : Models c A s) {st : State Γ n} (rng : InRange st) :
    Matched c (walk k d is xs A st.2) (Projective.execute degree (sequence d is) s st) := by
  induction is generalizing xs A s st with
  | nil => exact ⟨m,rfl,rfl⟩
  | cons i is ih =>
    have pos : 0 < d i := by have := (valid i).odd; omega
    have suffix := (divide_exact (a:=(is.map d).prod) w (valid i).small pos).1
    have r := slot_exact k u m (valid i) suffix (positive valid is) (rng i).1 (rng i).2
    let j := visit (is.map d).prod (d i) (st.2 i)
    have step := ih suffix r.1 (step_range degree st rng (i,readyBit s j))
    have stored := store_exact degree st i (readyBit s j) r.2.1
    rw [walk,sequence,Projective.execute]
    simp only [stored]
    exact ⟨step.1,step.2.1,congrArg₂ List.cons (congrArg (Prod.mk i) r.2.2.1) step.2.2⟩

#print axioms indices_exact
#print axioms store_exact
#print axioms positive
#print axioms prepare_exact
#print axioms walk_exact
end Chord.ActionLinks
