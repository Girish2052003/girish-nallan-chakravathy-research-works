import Bounded

/-! Functional interface between C90.Control and the classical failure game.
    The input record contains no H values. Only the key projection uses H. -/
namespace Chord.C90.Gates
open Control
variable {h c s m : Nat}

structure Input (h c s : Nat) where
  init : Bool
  cPresent : Bool
  sPresent : Bool
  unpacked : Bool
  odd : Bool
  key : Port 32
  ctLen : Nat
  skLen : Nat
  sk : Bytes (s+1)
  ct : Bytes c
  base : Bool
  identity : Bool
  pad : Bool
  encrypts : Bool
  candidate : Msg h
  code : Msg h → Bytes c

variable (q : Input h c s) (H J : Msg h → Bytes 32)

def finalCall : Recovery c :=
  ⟨q.base,q.identity,q.pad,⟨q.encrypts,q.code q.candidate,H q.candidate⟩⟩

def raw := Control.decaps q.init q.cPresent q.sPresent q.unpacked q.odd q.key
    q.ctLen q.skLen q.sk q.ct (finalCall q H)

def expose {α : Type} (r : Reply α) := if r.1 = ok then some r.2 else none

def formed := q.init && (valid q.key && q.cPresent && q.sPresent && (q.skLen == s+1)) &&
    (q.ctLen == c && q.unpacked)

def ready := formed q && !(q.odd && ((q.sk 0 &&& 240#8) != 0#8)) &&
    q.base && !q.identity && q.pad && q.encrypts

def accepted : Option (Msg h) :=
  if ready q && cmpBytes q.ct (q.code q.candidate) then some q.candidate else none

theorem accepted_iff (x : Msg h) :
    accepted q = some x ↔ ready q = true ∧ q.candidate = x ∧ q.code x = q.ct := by
  unfold accepted
  split
  · rename_i hpass
    obtain ⟨r,e⟩ := Bool.and_eq_true _ _ |>.mp hpass
    have hc := (matches_iff _ _).mp e
    simp only [Option.some.injEq]
    exact ⟨fun hxy => ⟨r,hxy,hxy ▸ hc.symm⟩, fun h => h.2.1⟩
  · rename_i no
    constructor
    · simp
    · rintro ⟨r,rfl,matchCode⟩
      exact False.elim (no (by simp [r,(matches_iff _ _).mpr matchCode.symm]))

theorem raw_status :
    (raw q H).1 = (raw q J).1 := by
  simp only [raw,Control.decaps,decBody,decFinish,badSecret,computedAll,finalCall]
  repeat' first | rfl | split

theorem opened :
    expose (raw q H) = (accepted q).map H := by
  unfold raw Control.decaps accepted ready formed
  cases t : q.init
  · simp [expose,ok,invalid]
  cases v : valid q.key && q.cPresent && q.sPresent && (q.skLen == s+1)
  · simp [expose,ok,invalid]
  cases w : (q.ctLen == c && q.unpacked)
  · simp [expose,ok,reject]
  simp only [decBody,dec_finish_exact,badSecret,computedAll,finalCall]
  cases e : (q.odd && ((q.sk 0 &&& 240#8) != 0#8))
  · cases b : q.base
    · simp [expose,ok,internal]
    cases z : q.identity
    · cases p : q.pad <;> cases f : q.encrypts <;> cases k : cmpBytes q.ct (q.code q.candidate) <;>
        simp [expose,ok,reject,internal]
    · simp [expose,invalid,ok]
  · simp [expose,invalid,ok]

theorem off_point (x : Msg h) (off : q.ct ≠ q.code x)
    (agree : ∀ y, y ≠ x → H y = J y) :
    expose (raw q H) = expose (raw q J) := by
  rw [opened,opened]
  cases eq : accepted q with
  | none => rfl
  | some y =>
    have ne : y ≠ x := by
      intro hxy
      subst y
      exact off ((accepted_iff q x).mp eq).2.2.symm
    exact congrArg some (agree y ne)

theorem different_keys (diff : expose (raw q H) ≠ expose (raw q J)) :
    ready q = true ∧ q.code q.candidate = q.ct ∧ H q.candidate ≠ J q.candidate := by
  rw [opened,opened] at diff
  cases eq : accepted q with
  | none => simp [eq] at diff
  | some y =>
    obtain ⟨g,rfl,e⟩ := (accepted_iff q y).mp eq
    exact ⟨g,e,by simpa [eq] using diff⟩

#print axioms accepted_iff
#print axioms raw_status
#print axioms opened
#print axioms off_point
#print axioms different_keys


variable (decode : Bytes m → Msg h) (done : Bytes m → Bool)
  (ts : Tapes m) (publicValid : Bool) (code : Msg h → Bytes c)

def selectedMessage : Option (Msg h) :=
  if !publicValid || (List.ofFn ts).any Option.isNone then none
  else match firstEligible (List.ofFn ts) with
    | none => none
    | some b => if done b then some (decode b) else none

def issue :=
  encBody publicValid ts (fun b => ⟨done b,code (decode b),H (decode b)⟩)

theorem sender_gate :
    expose (issue H decode done ts publicValid code) =
      (selectedMessage decode done ts publicValid).map (fun x => (code x,H x)) := by
  rw [issue,enc_exact]
  unfold encSpec selectedMessage
  generalize List.ofFn ts = xs
  cases publicValid with
  | false => simp [expose,ok,invalid]
  | true =>
    cases e : xs.any Option.isNone
    · cases k : firstEligible xs with
      | none => simp [k,e,expose,retry,ok]
      | some b => cases f : done b <;> simp [k,e,f,expose,internal,ok]
    · simp [e,expose,ok,random]

theorem sender_public :
    let a := issue H decode done ts publicValid code
    let b := issue J decode done ts publicValid code
    a.1 = b.1 ∧ a.2.1 = b.2.1 := by
  simp only [issue,enc_exact,encSpec]
  generalize List.ofFn ts = xs
  cases publicValid with
  | false => exact ⟨rfl,rfl⟩
  | true =>
    cases e : xs.any Option.isNone
    · cases k : firstEligible xs with
      | none => exact ⟨rfl,rfl⟩
      | some b => cases f : done b <;> simp [f]
    · exact ⟨rfl,rfl⟩

/-- Tie the abstraction to the same G table, public key and wire codec used
    by Exchange, for all 256 entries including any entropy failure. -/
theorem exchange_gate {Γ : Type} {salts : Nat} (X : Action h Γ)
    (C : Codec h salts (Bytes c)) (G : Msg h → Γ × Fin salts) (a : Γ) :
    expose (Exchange.send X C G H a decode done ts publicValid) =
      (selectedMessage decode done ts publicValid).map
        (fun x => (encrypt X C G (public X a) x, H x)) :=
  sender_gate H decode done ts publicValid (encrypt X C G (public X a))

/-- The excluded challenge is the entire code, regardless of other
    messages with matching H outputs. No injectivity of H is required. -/
theorem after_reveal (ct : Bytes c) (shown : Bytes 32) (x : Msg h)
    (winner : selectedMessage decode done ts publicValid = some x)
    (supplied : expose (issue H decode done ts publicValid q.code) = some (ct,shown))
    (different : q.ct ≠ ct) (agree : ∀ y, y ≠ x → H y = J y) :
    expose (raw q H) = expose (raw q J) := by
  rw [sender_gate,winner] at supplied
  have hc : q.code x = ct := congrArg Prod.fst (Option.some.inj supplied)
  exact off_point q H J x (hc.symm ▸ different) agree

#print axioms sender_gate
#print axioms sender_public
#print axioms exchange_gate
#print axioms after_reveal

end Chord.C90.Gates
