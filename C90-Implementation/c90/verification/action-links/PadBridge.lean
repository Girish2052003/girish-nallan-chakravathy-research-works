import DegreeLaw

/-! Successful action calls, the two public lifts, and the sender/receiver
    pads. Each invocation has two explicit obligations on its executed path,
    namely enough readiness events and agreement for its selected degrees. -/
namespace Chord.ActionLinks.Orbit
open Chord.C90.Limbs Chord.C90.ZWords Chord.C90.Schedule
open Chord.Abscissa.Array (Digits decode_unique)
variable {h bits : ℕ} [Fact (2*h+1).Prime] {Γ : Type} [AddCommGroup Γ]
variable {c : FieldCtx h} {qs : List ℕ}
variable (X : Action h Γ) (degree : Fin qs.length → Γ)

def exponent (degree : Fin qs.length → Γ) (e : Fin qs.length → ℤ) := ∑ i, e i • degree i

def arrayCall (c : FieldCtx h) (qs : List ℕ) (feed : Feed bits) (e : Fin qs.length → ℤ) :
    ArrayAction := fun xs =>
  match action c qs feed (padded c.cap xs) e with
  | none => []
  | some out => out.out.take c.n

omit [Fact (2*h+1).Prime] in
theorem take_active {xs : Digits} {a : R h} (ra : Represents c xs a) :
    (padded c.cap xs).take c.n = xs := by
  rw [padded,← ra.1.1,List.take_left]

structure Call (c : FieldCtx h) (feed : Feed bits) (e : Fin qs.length → ℤ) (g : Γ) : Prop where
  enough : ∀ i, (e i).natAbs ≤ ready i (actual c qs feed (encodedArray c (X.A g)) e).trace
  selected : Path X degree bits (invBits c)
    (history c qs feed (encodedArray c (X.A g)) e) (X.A g) (g,e)

/-- This theorem includes both the return status and every output limb. -/
theorem selected_success (ctx : Context c qs bits) (feed : Feed bits) (e : Fin qs.length → ℤ)
    (g : Γ) (rng : ∀ i, -8 ≤ e i ∧ e i ≤ 7) (call : Call X degree c feed e g) :
    action c qs feed (padded c.cap (encodedArray c (X.A g))) e =
      some ⟨padded c.cap (encodedArray c (X.act (exponent degree e) (X.A g))), true⟩ := by
  have ra := encoded_witness c (X.A g)
  have w := words_pad (c:=c) ra.1.limbs ra.1.size rfl
  have r : InRange (g,e) := rng
  obtain ⟨out,hit,ok⟩ := ch_act_exact ctx degree feed w ra.1.small r
  simp only [take_active ra,decode_unique ra] at ok
  obtain ⟨_,_,_,_,_,pass,finish,arr⟩ := ok
  have yes := pass.mpr call.enough
  have done := finish.mp yes
  unfold close at done
  split at done
  · have eq := Option.some.inj done
    have result := run_preserves X degree ctx _ _ _ r call.selected rfl
    dsimp only at result hit
    rw [eq,total] at result
    dsimp only at result
    rw [add_comm g,← X.comp] at result
    rw [yes,if_pos rfl,result] at arr
    rw [hit]
    cases out
    simp only at arr yes
    rw [arr,yes]
    rfl
  · contradiction

theorem call_represents (ctx : Context c qs bits) (feed : Feed bits) (e : Fin qs.length → ℤ)
    (g : Γ) (rng : ∀ i, -8 ≤ e i ∧ e i ≤ 7) (call : Call X degree c feed e g)
    {xs : Digits} (ra : Represents c xs (X.A g)) :
    Represents c (arrayCall c qs feed e xs) (X.act (exponent degree e) (X.A g)) := by
  rw [mont_unique ra (encoded_witness c _),arrayCall,selected_success X degree ctx feed e g rng call]
  have out := encoded_witness c (X.act (exponent degree e) (X.A g))
  simp only [take_active out]
  exact out

def orientation (k : Γ) : Γ :=
  if lift (public X k) = X.A k then k else -k

omit [Fact (2*h+1).Prime] in
theorem lift_orientation (k : Γ) : lift (public X k) = X.A (orientation X k) := by
  unfold orientation
  split
  · assumption
  · rename_i h
    rw [X.twist]
    exact (lift_fold _).resolve_left h

structure PairCalls (c : FieldCtx h) (feed : Feed bits) (e : Fin qs.length → ℤ) (k : Γ) :
    Prop where
  range : ∀ i, -8 ≤ e i ∧ e i ≤ 7
  direct : Call X degree c feed e (orientation X k)
  twisted : Call X degree c feed e (-orientation X k)

theorem action_at (ctx : Context c qs bits) {feed : Feed bits} {e : Fin qs.length → ℤ}
    {k : Γ} (calls : PairCalls X degree c feed e k) :
    ActionAt c X (exponent degree e) (public X k) (arrayCall c qs feed e) := by
  constructor
  · rw [lift_orientation]
    exact fun ra => call_represents X degree ctx feed e _ calls.range calls.direct ra
  · rw [lift_orientation,← X.twist]
    exact fun ra => call_represents X degree ctx feed e _ calls.range calls.twisted ra

/-- Four calls. Both sides use exactly the same per-role feed functions
    as their array actions, evaluated at the current coefficient bytes. -/
theorem live_roundtrip (ctx : Context c qs bits) (f b : Feed bits)
    (e d : Fin qs.length → ℤ) {pk eph : Digits} {buf : Buffers} {msg : Msg h}
    (recipient : Plain c pk (public X (exponent degree e)))
    (sender : Plain c eph (public X (exponent degree d)))
    (send : PairCalls X degree c f d (exponent degree e))
    (receive : PairCalls X degree c b e (exponent degree d))
    (input : Message c buf msg) :
    let k := constantsOf c
    let s := derivePad c k true pk (arrayCall c qs f d)
    let r := derivePad c k false eph (arrayCall c qs b e)
    s=r ∧ restorePair c k.modulus (translatePair c k.modulus buf s) r = buf :=
  pad_roundtrip (constantsOf c) recipient sender
    (action_at X degree ctx send) (action_at X degree ctx receive) input

#print axioms take_active
#print axioms selected_success
#print axioms call_represents
#print axioms lift_orientation
#print axioms action_at
#print axioms live_roundtrip
end Chord.ActionLinks.Orbit
