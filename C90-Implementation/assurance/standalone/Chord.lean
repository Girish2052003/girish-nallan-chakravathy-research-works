import Std
/-! Functional v1 Chord identities on canonical finite residues.
    No external packages. The curve action is an explicit interface. -/
namespace Chord
abbrev R (h : Nat) := Fin (2*h+1)
abbrev Digit (h : Nat) := Fin (h+1)
abbrev Pair (h : Nat) := R h × R h
abbrev Msg (h : Nat) := Digit h × Digit h

variable {b h : Nat}

def plus (x y : Fin b) : Fin b :=
  ⟨if x.val+y.val < b then x.val+y.val else x.val+y.val-b, by split <;> omega⟩
def minus (x y : Fin b) : Fin b :=
  ⟨if y.val ≤ x.val then x.val-y.val else b+x.val-y.val, by split <;> omega⟩
def neg (x : Fin b) : Fin b :=
  ⟨if x.val = 0 then 0 else b-x.val, by split <;> omega⟩
def half (x : R h) : R h :=
  ⟨if x.val % 2 = 0 then x.val/2 else (2*h+1+x.val)/2, by split <;> omega⟩

theorem neg_neg (x : Fin b) : neg (neg x) = x := by
  apply Fin.ext
  simp only [neg]
  split <;> split <;> omega

theorem plus_minus (x y : Fin b) : minus (plus x y) y = x := by
  apply Fin.ext
  simp only [plus,minus]
  split <;> split <;> omega

theorem minus_plus (x y : Fin b) : plus (minus x y) y = x := by
  apply Fin.ext
  simp only [plus,minus]
  split <;> split <;> omega

theorem neg_add (x y : Fin b) : plus (neg x) (neg y) = neg (plus x y) := by
  apply Fin.ext
  simp only [plus,neg]
  repeat' first | split | omega

theorem neg_sub (x y : Fin b) : minus (neg x) (neg y) = neg (minus x y) := by
  apply Fin.ext
  simp only [minus,neg]
  repeat' first | split | omega

theorem flip_add (x y : Fin b) : plus x (neg y) = minus x y := by
  apply Fin.ext
  simp only [plus,minus,neg]
  repeat' first | split | omega

theorem flip_sub (x y : Fin b) : minus x (neg y) = plus x y := by
  rw [← flip_add, neg_neg]

theorem half_double (x : R h) : half (plus x x) = x := by
  apply Fin.ext
  simp only [half,plus]
  repeat' first | split | omega

theorem double_half (x : R h) : plus (half x) (half x) = x := by
  apply Fin.ext
  simp only [half,plus]
  repeat' first | split | omega

theorem sum_diff (x y : Fin b) : plus (plus x y) (minus x y) = plus x x := by
  apply Fin.ext
  simp only [plus,minus]
  repeat' first | split | omega

theorem diff_diff (x y : Fin b) : minus (plus x y) (minus x y) = plus y y := by
  apply Fin.ext
  simp only [plus,minus]
  repeat' first | split | omega

theorem sum_double (x y : Fin b) :
    plus (plus x y) (plus x y) = plus (plus x x) (plus y y) := by
  apply Fin.ext
  simp only [plus]
  repeat' first | split | omega

theorem diff_double (x y : Fin b) :
    plus (minus x y) (minus x y) = minus (plus x x) (plus y y) := by
  apply Fin.ext
  simp only [plus,minus]
  repeat' first | split | omega

def fold (x : R h) : Digit h :=
  ⟨min x.val (neg x).val, by simp only [neg]; split <;> omega⟩

def lift (x : Digit h) : R h := ⟨x.val, by omega⟩

theorem T1_range (x : R h) :
    (fold x).val = min x.val (neg x).val := rfl

theorem fold_neg (x : R h) : fold (neg x) = fold x := by
  apply Fin.ext
  rw [T1_range, T1_range, neg_neg, Nat.min_comm]

theorem lift_fold (x : R h) : lift (fold x) = x ∨ lift (fold x) = neg x := by
  by_cases e : x.val ≤ (neg x).val
  · exact Or.inl (Fin.ext (Nat.min_eq_left e))
  · exact Or.inr (Fin.ext (Nat.min_eq_right (by omega)))

theorem fold_lift (x : Digit h) : fold (lift x) = x := by
  apply Fin.ext
  simp only [fold,lift,neg]
  split <;> omega

theorem T1 (x y : R h) : fold x = fold y ↔ x = y ∨ x = neg y := by
  constructor
  · intro eq
    have e := lift_fold x
    rw [eq] at e
    rcases e with e|e <;> rcases lift_fold y with f|f
    · exact Or.inl (e.symm.trans f)
    · exact Or.inr (e.symm.trans f)
    · right
      rw [← f,e,neg_neg]
    · left
      have n := congrArg neg (e.symm.trans f)
      simpa only [neg_neg] using n
  · rintro (rfl|rfl)
    · rfl
    · exact fold_neg y

def mid (q : Pair h) : Pair h := (half (plus q.1 q.2),half (minus q.1 q.2))
def unmid (q : Pair h) : Pair h := (plus q.1 q.2,minus q.1 q.2)

theorem T2_left (q : Pair h) : unmid (mid q) = q := by
  apply Prod.ext
  · change plus (half (plus q.1 q.2)) (half (minus q.1 q.2)) = q.1
    rw [← half_double (plus _ _), sum_double, double_half, double_half, sum_diff, half_double]
  · change minus (half (plus q.1 q.2)) (half (minus q.1 q.2)) = q.2
    rw [← half_double (minus _ _), diff_double, double_half, double_half, diff_diff, half_double]

theorem T2_right (q : Pair h) : mid (unmid q) = q := by
  simp only [mid,unmid,sum_diff,diff_diff,half_double]

def chord (q : Pair h) : Msg h := (fold (mid q).1, fold (mid q).2)
def orbit (p q : Pair h) :=
  p = q ∨ p = (q.2,q.1) ∨ p = (neg q.1,neg q.2) ∨ p = (neg q.2,neg q.1)

theorem swap (u v : R h) : chord (v,u) = chord (u,v) := by
  suffices ∀ q : Pair h, chord ((unmid q).2,(unmid q).1) = chord (unmid q) by
    simpa only [T2_left] using this (mid (u,v))
  intro q
  have e : ((unmid q).2,(unmid q).1) = unmid (q.1,neg q.2) := by
    simp only [unmid,flip_add,flip_sub]
  rw [e]
  simp only [chord,T2_right,fold_neg]

theorem negate (u v : R h) : chord (neg u,neg v) = chord (u,v) := by
  suffices ∀ q : Pair h, chord (neg (unmid q).1,neg (unmid q).2) = chord (unmid q) by
    simpa only [T2_left] using this (mid (u,v))
  intro q
  have e : (neg (unmid q).1,neg (unmid q).2) = unmid (neg q.1,neg q.2) := by
    simp only [unmid,neg_add,neg_sub]
  rw [e]
  simp only [chord,T2_right,fold_neg]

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
        rw [x,y,flip_add,flip_sub]
      · right; right; right
        rw [x,y,← neg_neg (mid q).2,neg_add,neg_sub,flip_add,flip_sub,neg_neg]
      · right; right; left
        rw [x,y,neg_add,neg_sub]
    simpa only [T2_left] using go
  · rintro (rfl|rfl|rfl|rfl)
    · rfl
    · exact swap _ _
    · exact negate _ _
    · exact (negate _ _).trans (swap _ _)

theorem T3_onto (m : Msg h) : ∃ q, chord q = m := by
  refine ⟨unmid (lift m.1,lift m.2),?_⟩
  simp only [chord,T2_right,fold_lift]

/-- The only two group identities required are commutativity and
    reversal of a difference. All action laws are assumptions about
    computed coefficients and are stated on the base orbit. -/
structure Action (h : Nat) (Γ : Type) where
  add : Γ → Γ → Γ
  inv : Γ → Γ
  comm : ∀ a b, add a b = add b a
  reverse : ∀ a b, add b (inv a) = inv (add a (inv b))
  A : Γ → R h
  act : Γ → R h → R h
  comp : ∀ g k, act g (A k) = A (add g k)
  twist : ∀ g, A (inv g) = neg (A g)

variable {Γ : Type} (X : Action h Γ)

def public (a : Γ) := fold (X.A a)
def target (a b : Γ) := chord (X.A (X.add a b), X.A (X.add a (X.inv b)))
def sender (b : Γ) (u : Digit h) :=
  chord (X.act b (lift u), neg (X.act b (neg (lift u))))
def receiver (a : Γ) (v : Digit h) :=
  chord (X.act a (lift v), X.act a (neg (lift v)))

theorem T4_sender (a b : Γ) : sender X b (public X a) = target X a b := by
  have cross : X.act b (neg (X.A a)) = neg (X.A (X.add a (X.inv b))) := by
    rw [← X.twist, X.comp, X.reverse a b, X.twist]
  unfold sender public target
  rcases lift_fold (X.A a) with e|e
  · rw [e,X.comp,X.comm b a,cross,neg_neg]
  · rw [e,neg_neg,X.comp,X.comm b a,cross,negate,swap]

theorem T4_receiver (a b : Γ) : receiver X a (public X b) = target X a b := by
  have cross : X.act a (neg (X.A b)) = X.A (X.add a (X.inv b)) := by
    rw [← X.twist, X.comp]
  unfold receiver public target
  rcases lift_fold (X.A b) with e|e
  · rw [e,X.comp,cross]
  · rw [e,neg_neg,X.comp,cross,swap]

theorem T4 (a b : Γ) : sender X b (public X a) = receiver X a (public X b) :=
  (T4_sender X a b).trans (T4_receiver X a b).symm

theorem target_well_defined {a a' b b' : Γ} (u : public X a = public X a')
    (v : public X b = public X b') : target X a b = target X a' b' := by
  rw [← T4_sender X a b,u,T4_sender,← T4_receiver X a' b,v,T4_receiver]

def translate (x t : Msg h) : Msg h := (plus x.1 t.1,plus x.2 t.2)
def recoverMsg (x t : Msg h) : Msg h := (minus x.1 t.1,minus x.2 t.2)

theorem T5 (t x : Msg h) :
    recoverMsg (translate x t) t = x ∧ translate (recoverMsg x t) t = x := by
  simp [translate,recoverMsg,plus_minus,minus_plus]

abbrev Packet (h salts : Nat) := Fin salts × Digit h × Msg h

variable {salts : Nat} {W K : Type}

def emit (u : Digit h) (m : Msg h) (c : Γ × Fin salts) : Packet h salts :=
  (c.2, public X c.1, translate m (sender X c.1 u))
def recover (a : Γ) (p : Packet h salts) := recoverMsg p.2.2 (receiver X a p.2.1)

theorem T6_raw (a : Γ) (m : Msg h) (c : Γ × Fin salts) :
    recover X a (emit X (public X a) m c) = m := by
  simp only [recover,emit,T4]
  exact (T5 _ _).1

/-- The parser may reject arbitrary strings. The sole codec hypothesis
    concerns successful encryption at this recipient. -/
structure Codec (h salts : Nat) (W : Type) where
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
theorem injection : ∀ m n, encrypt X C G (public X a) m = encrypt X C G (public X a) n → m = n := by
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
