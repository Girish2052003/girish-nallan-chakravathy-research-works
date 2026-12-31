import Mathlib.Data.ZMod.Basic
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Abel

/-!
Functional specification of SG-DIFRA Chord KEM v1.
The prime-field formulas only need an odd modulus here. A concrete
CSIDH action must realize the action equations before these results
can be applied to a particular implementation.
-/
namespace Chord

abbrev R (h : ℕ) := ZMod (2 * h + 1)
abbrev Digit (h : ℕ) := ZMod (h + 1)
abbrev Pair (h : ℕ) := R h × R h
abbrev Msg (h : ℕ) := Digit h × Digit h

variable {h : ℕ}

def fold (x : R h) : Digit h := ↑(min x.val (-x).val)
def lift (x : Digit h) : R h := ↑x.val

theorem T1_range (x : R h) :
    (fold x).val = min x.val (-x).val := by
  apply ZMod.val_cast_of_lt
  rw [ZMod.neg_val]
  split <;> omega

theorem fold_neg (x : R h) : fold (-x) = fold x := by
  simp only [fold, neg_neg, min_comm]

theorem lift_fold (x : R h) : lift (fold x) = x ∨ lift (fold x) = -x := by
  rw [lift, T1_range]
  rcases le_total x.val (-x).val with e|e
  · left
    rw [min_eq_left e, ZMod.natCast_zmod_val]
  · right
    rw [min_eq_right e, ZMod.natCast_zmod_val]

theorem fold_lift (x : Digit h) : fold (lift x) = x := by
  have b := ZMod.val_lt x
  have val : (lift x).val = x.val :=
    ZMod.val_cast_of_lt (by omega)
  apply ZMod.val_injective (h+1)
  rw [T1_range, ZMod.neg_val]
  split
  · rename_i e
    rw [e, ZMod.val_zero] at val
    omega
  · omega

/-- Two residues have the same canonical digit precisely up to sign. -/
theorem T1 (x y : R h) :
    fold x = fold y ↔ x = y ∨ x = -y := by
  constructor
  · intro eq
    have e := lift_fold x
    rw [eq] at e
    rcases e with e|e <;> rcases lift_fold y with f|f
    · exact Or.inl (e.symm.trans f)
    · exact Or.inr (e.symm.trans f)
    · right
      rw [← f, e, neg_neg]
    · exact Or.inl (neg_injective (e.symm.trans f))
  · rintro (rfl|rfl)
    · rfl
    · exact fold_neg y

theorem inv_two : (2 : R h) * ↑(h+1) = 1 := by
  have e : ((2*h+1 : ℕ) : R h) = 0 := ZMod.natCast_self _
  simp only [Nat.cast_add,Nat.cast_mul,Nat.cast_two,Nat.cast_one] at e ⊢
  calc
    _ = (2 * (h : R h) + 1) + 1 := by ring
    _ = _ := by rw [e, zero_add]

def half (x : R h) := x * ↑(h+1)
def mid (q : Pair h) : Pair h := (half (q.1+q.2), half (q.1-q.2))
def unmid (q : Pair h) : Pair h := (q.1+q.2,q.1-q.2)

private theorem half_double (x : R h) : half (2*x) = x := by
  rw [half, mul_comm 2 x, mul_assoc, inv_two, mul_one]

theorem T2_left (q : Pair h) : unmid (mid q) = q := by
  apply Prod.ext
  · change half (q.1 + q.2) + half (q.1 - q.2) = q.1
    calc
      _ = half (2*q.1) := by unfold half; ring
      _ = _ := half_double _
  · change half (q.1 + q.2) - half (q.1 - q.2) = q.2
    calc
      _ = half (2*q.2) := by unfold half; ring
      _ = _ := half_double _

theorem T2_right (q : Pair h) : mid (unmid q) = q := by
  apply Prod.ext
  · change half (q.1 + q.2 + (q.1 - q.2)) = q.1
    rw [show q.1 + q.2 + (q.1 - q.2) = 2*q.1 by ring,half_double]
  · change half (q.1 + q.2 - (q.1 - q.2)) = q.2
    rw [show q.1 + q.2 - (q.1 - q.2) = 2*q.2 by ring,half_double]

def chord (q : Pair h) : Msg h := (fold (mid q).1, fold (mid q).2)
def orbit (p q : Pair h) :=
  p = q ∨ p = (q.2, q.1) ∨ p = (-q.1,-q.2) ∨ p = (-q.2,-q.1)

theorem swap (u v : R h) : chord (v,u) = chord (u,v) := by
  have e : half (v-u) = -half (u-v) := by unfold half; ring
  simp only [chord,mid,e,add_comm v u,fold_neg]

theorem negate (u v : R h) : chord (-u,-v) = chord (u,v) := by
  have e : half (-u + -v) = -half (u+v) := by unfold half; ring
  have f : half (-u - -v) = -half (u-v) := by unfold half; ring
  simp only [chord,mid,e,f,fold_neg]

/-- Classifies the full orbit, including coincident points and zeros. -/
theorem T3 (p q : Pair h) : chord p = chord q ↔ orbit p q := by
  constructor
  · intro eq
    have x := (T1 (mid p).1 (mid q).1).mp (congrArg Prod.fst eq)
    have y := (T1 (mid p).2 (mid q).2).mp (congrArg Prod.snd eq)
    have go : orbit (unmid (mid p)) (unmid (mid q)) := by
      unfold orbit unmid
      rcases x with x|x <;> rcases y with y|y
      · exact Or.inl (by rw [x,y])
      · right; left
        rw [x,y]
        apply Prod.ext <;> dsimp <;> ring
      · right; right; right
        rw [x,y]
        apply Prod.ext <;> dsimp <;> ring
      · right; right; left
        rw [x,y]
        apply Prod.ext <;> dsimp <;> ring
    simpa only [T2_left] using go
  · rintro (rfl|rfl|rfl|rfl)
    · rfl
    · exact swap _ _
    · exact negate _ _
    · exact (negate _ _).trans (swap _ _)

theorem T3_onto (m : Msg h) : ∃ q, chord q = m := by
  refine ⟨unmid (lift m.1,lift m.2),?_⟩
  rw [chord,T2_right]
  simp only [fold_lift]

/-- Only action on base-orbit coefficients is used. -/
structure Action (h : ℕ) (Γ : Type) [AddCommGroup Γ] where
  A : Γ → R h
  act : Γ → R h → R h
  comp : ∀ g k, act g (A k) = A (g+k)
  twist : ∀ g, A (-g) = -A g

variable {Γ : Type} [AddCommGroup Γ] (X : Action h Γ)

def public (a : Γ) := fold (X.A a)
def target (a b : Γ) := chord (X.A (a+b), X.A (a-b))
def sender (b : Γ) (u : Digit h) :=
  chord (X.act b (lift u), -(X.act b (-lift u)))
def receiver (a : Γ) (v : Digit h) :=
  chord (X.act a (lift v), X.act a (-lift v))

theorem T4_sender (a b : Γ) : sender X b (public X a) = target X a b := by
  have cross : X.act b (-X.A a) = -X.A (a-b) := by
    rw [← X.twist, X.comp, show b + -a = -(a-b) by abel, X.twist]
  unfold sender public target
  rcases lift_fold (X.A a) with e|e
  · rw [e, X.comp, add_comm b a, cross, neg_neg]
  · rw [e, neg_neg, X.comp, add_comm b a,cross,negate,swap]

theorem T4_receiver (a b : Γ) : receiver X a (public X b) = target X a b := by
  have cross : X.act a (-X.A b) = X.A (a-b) := by
    rw [← X.twist, X.comp, sub_eq_add_neg]
  unfold receiver public target
  rcases lift_fold (X.A b) with e|e
  · rw [e,X.comp,cross]
  · rw [e,neg_neg,X.comp,cross,swap]

theorem T4 (a b : Γ) : sender X b (public X a) = receiver X a (public X b) :=
  (T4_sender X a b).trans (T4_receiver X a b).symm

theorem target_well_defined {a a' b b' : Γ} (u : public X a = public X a')
    (v : public X b = public X b') : target X a b = target X a' b' := by
  rw [← T4_sender X a b,u,T4_sender,← T4_receiver X a' b,v,T4_receiver]

theorem T5 (t : Msg h) : Function.Bijective (fun m : Msg h => m+t) :=
  ⟨fun _ _ h => add_right_cancel h, fun m => ⟨m-t, sub_add_cancel _ _⟩⟩

abbrev Packet (h salts : ℕ) := Fin salts × Digit h × Msg h

variable {salts : ℕ} {W K : Type}

def emit (u : Digit h) (m : Msg h) (c : Γ × Fin salts) : Packet h salts :=
  (c.2, public X c.1, m + sender X c.1 u)
def recover (a : Γ) (p : Packet h salts) := p.2.2 - receiver X a p.2.1

theorem T6_raw (a : Γ) (m : Msg h) (c : Γ × Fin salts) :
    recover X a (emit X (public X a) m c) = m := by
  simp only [recover,emit,T4,add_sub_cancel_right]

/-- The parser may reject arbitrary strings. The sole codec hypothesis
    concerns successful encryption at this recipient. -/
structure Codec (h salts : ℕ) (W : Type) where
  pack : Packet h salts → W
  parse : W → Option (Packet h salts)

variable (C : Codec h salts W) (G : Msg h → Γ × Fin salts) (H : Msg h → K)

def encrypt (u : Digit h) (m : Msg h) := C.pack (emit X u m (G m))
def decrypt (a : Γ) (w : W) := (C.parse w).map (recover X a)
def honest (a : Γ) : Prop :=
  ∀ m, C.parse (encrypt X C G (public X a) m) = some (emit X (public X a) m (G m))

variable (a : Γ) (ok : honest X C G a)

include ok in
theorem T6 (m : Msg h) :
    decrypt X C a (encrypt X C G (public X a) m) = some m := by
  rw [decrypt, ok m]
  change some (recover X a (emit X (public X a) m (G m))) = some m
  rw [T6_raw]

include ok in
theorem injection : Function.Injective (encrypt X C G (public X a)) := by
  intro m n e
  have h := congrArg (decrypt X C a) e
  rw [T6 X C G a ok,T6 X C G a ok] at h
  exact Option.some.inj h

variable [DecidableEq W]

def decaps (w : W) : Option K :=
  match decrypt X C a w with
  | none => none
  | some m => if encrypt X C G (public X a) m = w then some (H m) else none

include ok in
theorem T7 (m : Msg h) :
    decaps X C G H a (encrypt X C G (public X a) m) = some (H m) := by
  rw [decaps, T6 X C G a ok]
  simp

include ok in
theorem T8 (w : W) (k : K) :
    decaps X C G H a w = some k ↔
      ∃ m, encrypt X C G (public X a) m = w ∧ H m = k := by
  constructor
  · unfold decaps
    cases e : decrypt X C a w with
    | none => simp
    | some m =>
      by_cases ct : encrypt X C G (public X a) m = w
      · simp only [if_pos ct, Option.some.injEq]
        exact fun hk => ⟨m,ct,hk⟩
      · simp [ct]
  · rintro ⟨m,rfl,rfl⟩
    exact T7 X C G H a ok m

include ok in
theorem reject_iff (w : W) : decaps X C G H a w = none ↔
    ¬ ∃ m, encrypt X C G (public X a) m = w := by
  constructor
  · rintro no ⟨m,rfl⟩
    rw [T7 X C G H a ok] at no
    contradiction
  · intro no
    cases e : decaps X C G H a w with
    | none => rfl
    | some k =>
      obtain ⟨m,ct,_⟩ := (T8 X C G H a ok w k).mp e
      exact (no ⟨m,ct⟩).elim

#print axioms T1_range
#print axioms T1
#print axioms fold_lift
#print axioms lift_fold
#print axioms T2_left
#print axioms T2_right
#print axioms T3
#print axioms T3_onto
#print axioms T4_sender
#print axioms T4_receiver
#print axioms T4
#print axioms target_well_defined
#print axioms T5
#print axioms T6_raw
#print axioms T6
#print axioms injection
#print axioms T7
#print axioms T8
#print axioms reject_iff
end Chord
