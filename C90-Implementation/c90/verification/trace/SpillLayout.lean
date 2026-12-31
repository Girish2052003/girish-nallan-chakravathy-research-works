import TraceContract

/-! Address ranges are half-open byte intervals in a common coordinate
    system relative to the function entry stack pointer. -/
namespace Chord.C90.Trace

structure Span where
  lo : Nat
  hi : Nat

def Inside (s : Span) (i : Nat) := s.lo ≤ i ∧ i < s.hi

def separate (a b : Span) := decide (a.hi ≤ b.lo ∨ b.hi ≤ a.lo)

structure Fixed where
  slot : Span
  atom : Nat

structure StoreSite where
  bytes : Span
  invalidates : Nat

/-- The nonspill ranges include directly addressed ordinary objects,
    incoming and outgoing ABI slots, the child stack below a call, and
    the ordinary data area above the private slots. -/
structure Layout where
  zone : Span
  cells : List Fixed
  other : List Span
  writes : List StoreSite

def contained (outer inner : Span) :=
  decide (outer.lo ≤ inner.lo ∧ inner.lo < inner.hi ∧ inner.hi ≤ outer.hi)

def accountsFor (c : Fixed) (w : StoreSite) :=
  separate c.slot w.bytes || w.invalidates.testBit c.atom

def layoutOK (f : Layout) : Bool :=
  f.cells.all (fun c => contained f.zone c.slot && f.writes.all (accountsFor c)) &&
    f.other.all (separate f.zone)

def putRange (span : Span) (data old : Store) : Store :=
  fun i => if span.lo ≤ i ∧ i < span.hi then data i else old i

theorem separate_avoids {s t : Span} (ok : separate s t = true)
    {i : Nat} (h : Inside s i) : ¬ Inside t i := by
  simp only [separate,decide_eq_true_eq] at ok
  unfold Inside at h ⊢
  omega

theorem zone_protected {f : Layout} (pass : layoutOK f = true)
    (c : Fixed) (mem : c ∈ f.cells) (region : Span) (ordinary : region ∈ f.other)
    (i : Nat) (loc : Inside c.slot i) : ¬ Inside region i := by
  simp only [layoutOK,Bool.and_eq_true,List.all_eq_true] at pass
  have inside := (pass.1 c mem).1
  simp only [contained,decide_eq_true_eq] at inside
  apply separate_avoids (pass.2 region ordinary)
  unfold Inside at loc ⊢
  omega

def allowedWrite (f : Layout) (c : Fixed) (s : Span) : Prop :=
  (∃ r ∈ f.other, ∀ b, Inside s b → Inside r b) ∨
    (∃ w ∈ f.writes, s = w.bytes ∧ w.invalidates.testBit c.atom = false)

theorem unaffected {f : Layout} (pass : layoutOK f = true)
    (c : Fixed) (mem : c ∈ f.cells) {s : Span} (valid : allowedWrite f c s)
    (data old : Store) (i : Nat) (loc : Inside c.slot i) :
    putRange s data old i = old i := by
  have avoid : ¬Inside s i := by
    rcases valid with ⟨r,h,inside⟩ | ⟨w,h,rfl,untouched⟩
    · exact fun hit => zone_protected pass c mem r h i loc (inside i hit)
    · simp only [layoutOK,Bool.and_eq_true,List.all_eq_true] at pass
      have one := (pass.1 c mem).2 w h
      simp only [accountsFor,untouched,Bool.or_false] at one
      exact separate_avoids one loc
  exact if_neg avoid

/-- Any number of permitted stores preserves every byte of the tracked
    slot until a store explicitly invalidates its agreement fact. -/
theorem preserves_bytes {f : Layout} (pass : layoutOK f = true)
    (c : Fixed) (mem : c ∈ f.cells) (stores : List (Span × Store))
    (bounds : ∀ s ∈ stores, allowedWrite f c s.1)
    (old : Store) (i : Nat) (loc : Inside c.slot i) :
    (stores.foldl (fun x s => putRange s.1 s.2 x) old) i = old i := by
  induction stores generalizing old with
  | nil => rfl
  | cons s rest ih =>
    rw [List.foldl_cons,ih (fun r hr => bounds r (List.mem_cons_of_mem _ hr))]
    exact unaffected pass c mem (bounds s (List.mem_cons_self ..)) _ _ i loc

def ProtectedLayout (f : Layout) :=
  ∀ c ∈ f.cells, ∀ stores : List (Span × Store),
    (∀ s ∈ stores, allowedWrite f c s.1) →
    ∀ old : Store, ∀ i, Inside c.slot i →
      (stores.foldl (fun x s => putRange s.1 s.2 x) old) i = old i

theorem certifyLayout {f : Layout} (pass : layoutOK f = true) : ProtectedLayout f :=
  fun c mem stores bounds old i loc => preserves_bytes pass c mem stores bounds old i loc

#print axioms separate_avoids
#print axioms zone_protected
#print axioms unaffected
#print axioms preserves_bytes
#print axioms certifyLayout
end Chord.C90.Trace
