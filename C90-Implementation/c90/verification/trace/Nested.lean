import Calls

namespace Chord.C90.Trace

inductive Signal
  | step (symbol : Nat) (event : Event)
  | openCall (symbol : Nat)
  | closeCall (symbol : Nat)

abbrev exitBase := 0x100000

variable {σ τ : Type}

/-- The event at a call records its local continuation label. A nested
    activation contributes its own complete sequence before the continuation.
    This relation has no bound on recursion depth or local loop iterations. -/
inductive Execution (p : Library) (r : Runtime σ) :
    Job → Nat → Vertex → σ → List Signal → Prop
  | stop {j t v x} (terminal : exitBase ≤ (r.machine j).pc x) :
      Execution p r j t v x []
  | ordinary {j t a x rest}
      (active : (r.machine j).pc x < exitBase)
      (mem : a ∈ (p.code j.symbol).graph)
      (jump : ((r.machine j).event t x).nextPC = a.dst.pc)
      (simple : r.child j t x = none)
      (tail : Execution p r j (t+1) a.dst ((r.machine j).next t x) rest) :
      Execution p r j t a.src x (.step j.symbol ((r.machine j).event t x) :: rest)
  | nested {j t a x u z inside rest}
      (active : (r.machine j).pc x < exitBase)
      (mem : a ∈ (p.code j.symbol).graph)
      (jump : ((r.machine j).event t x).nextPC = a.dst.pc)
      (call : r.child j t x = some (u,z))
      (child : Execution p r u 0 (p.entry u.symbol) z inside)
      (tail : Execution p r j (t+1) a.dst ((r.machine j).next t x) rest) :
      Execution p r j t a.src x (.step j.symbol ((r.machine j).event t x) ::
        .openCall u.symbol :: (inside ++ (.closeCall u.symbol :: rest)))

variable {p : Library} {e : Protocol} {r : Runtime σ} {s : Runtime τ}
  {j : Job} {v w : Vertex} {x : σ} {y : τ} {t : Nat} {xs ys : List Signal}

theorem simulate_nested (left : Implements p e r) (right : Implements p e s)
    (run : Execution p r j t v x xs) (same : Related r s j t v x y) :
    Execution p s j t v y xs := by
  induction run generalizing y with
  | stop terminal =>
    apply Execution.stop
    rw [same.pcRight,← same.pcLeft]
    exact terminal
  | @ordinary j t a x rest active mem jump simple _ ih =>
    obtain ⟨head,next,dispatch⟩ := local_step left right mem same jump
    rw [simple] at dispatch
    cases h : s.child j t y with
    | some u => rw [h] at dispatch; contradiction
    | none =>
      rw [head]
      exact .ordinary (by rw [same.pcRight,← same.pcLeft]; exact active)
        mem (head ▸ jump) h (ih next)
  | @nested j t a x u z inside rest active mem jump call _ _ child tail =>
    obtain ⟨head,next,dispatch⟩ := local_step left right mem same jump
    rw [call] at dispatch
    cases h : s.child j t y with
    | none => rw [h] at dispatch; contradiction
    | some pair =>
      obtain ⟨b,q⟩ := pair
      rw [h] at dispatch
      obtain ⟨rfl,start⟩ := dispatch
      rw [head]
      exact .nested (by rw [same.pcRight,← same.pcLeft]; exact active)
        mem (head ▸ jump) h (child start) (tail next)

theorem deterministic (first : Execution p r j t v x xs) (second : Execution p r j t w x ys) :
    xs = ys := by
  induction first generalizing w ys with
  | stop done =>
    cases second with
    | stop => rfl
    | ordinary active => exact False.elim (Nat.not_lt.mpr done active)
    | nested active => exact False.elim (Nat.not_lt.mpr done active)
  | ordinary active _ _ simple _ ih =>
    cases second with
    | stop done => exact False.elim (Nat.not_lt.mpr done active)
    | ordinary _ _ _ _ tail => rw [ih tail]
    | nested _ _ _ call => rw [simple] at call; contradiction
  | nested active _ _ call _ _ ci ti =>
    cases second with
    | stop done => exact False.elim (Nat.not_lt.mpr done active)
    | ordinary _ _ _ simple => rw [simple] at call; contradiction
    | nested _ _ _ other child tail =>
      rw [call,Option.some.injEq,Prod.mk.injEq] at other
      obtain ⟨rfl,rfl⟩ := other
      rw [ci child,ti tail]

def NestedAgreement (lib : Library) :=
  ∀ {α β : Type} (a : Runtime α) (b : Runtime β) (policy : Protocol),
    Implements lib policy a → Implements lib policy b →
    ∀ j x y xs ys, Related a b j 0 (lib.entry j.symbol) x y →
      Execution lib a j 0 (lib.entry j.symbol) x xs →
      Execution lib b j 0 (lib.entry j.symbol) y ys → xs = ys

theorem nested_trace (lib : Library) : NestedAgreement lib := by
  intro α β a b policy left right j x y xs ys same first second
  exact deterministic (simulate_nested left right first same) second

#print axioms simulate_nested
#print axioms deterministic
#print axioms nested_trace
end Chord.C90.Trace
