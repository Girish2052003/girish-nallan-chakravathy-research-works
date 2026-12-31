import SpillLayout

namespace Chord.C90.Trace.Ranges

/-- All starts in [first,last] at this PC, including any gaps between
    observed starts. The length in bytes is fixed within a band. -/
structure Band where
  pc : Nat
  stack : Bool
  window : Span
  object : Span
  first : Nat
  last : Nat
  width : Nat

def checks (r : Band) : Bool :=
  decide (r.window.lo ≤ r.object.lo ∧ r.object.lo ≤ r.first ∧
          r.first ≤ r.last ∧ 0 < r.width ∧ r.last + r.width ≤ r.object.hi ∧
          r.object.hi ≤ r.window.hi)

def visits (r : Band) (start : Nat) : Prop :=
  r.first ≤ start ∧ start ≤ r.last

def Covers (rs : List Band) : Prop :=
  ∀ r ∈ rs, ∀ start, visits r start →
    ∀ byte, byte < r.width →
    Inside r.object (start+byte) ∧ Inside r.window (start+byte)

theorem certificate {rs : List Band} (pass : rs.all checks = true) :
    Covers rs := by
  intro r mem start hit byte lt
  have good := List.all_eq_true.mp pass r mem
  simp only [checks,decide_eq_true_eq] at good
  unfold visits at hit
  unfold Inside
  omega

/-- Relocate a checked window into a non-wrapping machine object. Stack
    coordinates use a fixed positive bias, absorbed by the supplied base. -/
theorem relocated {rs : List Band} (pass : Covers rs)
    {r : Band} (mem : r ∈ rs) {base start byte : Nat}
    (room : base+r.window.hi ≤ 2^64) (hit : visits r start)
    (lt : byte < r.width) :
    (base+start+byte) % 2^64 = base+start+byte ∧
    Inside ⟨base+r.object.lo,base+r.object.hi⟩ (base+start+byte) := by
  have bounds := pass r mem start hit byte lt
  simp only [Inside] at bounds ⊢
  exact ⟨Nat.mod_eq_of_lt (by omega),by omega⟩

/-- Express ordinary stores as permitted writes for the existing spill
    preservation theorem whenever the checked window is a declared region. -/
theorem permitted {rs : List Band} (pass : Covers rs)
    {r : Band} (mem : r ∈ rs) {start : Nat} (hit : visits r start)
    {f : Layout} (window : r.window ∈ f.other) (c : Fixed) :
    allowedWrite f c ⟨start,start+r.width⟩ := by
  refine Or.inl ⟨r.window,window,?_⟩
  intro i atByte
  simp only [Inside] at atByte
  have h := (pass r mem start hit (i-start) (by omega)).2
  rw [Nat.add_sub_of_le atByte.1] at h
  exact h

structure Update where
  band : Band
  start : Nat
  data : Store

def apply (s : Store) (u : Update) :=
  putRange ⟨u.start,u.start+u.band.width⟩ u.data s

/-- No assumption that the original list of ordinary regions already
    includes the candidate windows. Directly prove preservation for any
    protected byte outside each participating window. -/
theorem preserves {rs : List Band} (pass : Covers rs)
    (updates : List Update) (i : Nat)
    (ok : ∀ u ∈ updates, u.band ∈ rs ∧ visits u.band u.start ∧ ¬ Inside u.band.window i)
    (old : Store) : (updates.foldl apply old) i = old i := by
  induction updates generalizing old with
  | nil => rfl
  | cons u us ih =>
    rw [List.foldl_cons,ih (fun v h => ok v (List.mem_cons_of_mem u h))]
    obtain ⟨mem,hit,away⟩ := ok u (List.mem_cons_self ..)
    have disjoint : ¬ (u.start ≤ i ∧ i < u.start+u.band.width) := by
      intro loc
      have inside := (pass u.band mem u.start hit (i-u.start) (by omega)).2
      rw [Nat.add_sub_of_le loc.1] at inside
      exact away inside
    exact if_neg disjoint

/-- Exact abstract addresses at the byte store of the matched ch_clear
    loop. RSI becomes base+len. Each iteration copies RDI to RAX, advances
    RDI, stores at RAX and compares the advanced RDI against RSI. -/
inductive ClearVisit (base len : Nat) : Nat → Prop where
  | enter (nz : len ≠ 0) : ClearVisit base len base
  | back {p : Nat} (prev : ClearVisit base len p)
      (jne : (p+1) % 2^64 ≠ (base+len) % 2^64) :
      ClearVisit base len ((p+1) % 2^64)

theorem clear_bounds {base len p : Nat} (span : base+len < 2^64)
    (event : ClearVisit base len p) :
    Inside ⟨base,base+len⟩ p ∧ (p+1) % 2^64 = p+1 := by
  induction event with
  | enter nz =>
    simp only [Inside]
    exact ⟨by omega,Nat.mod_eq_of_lt (by omega)⟩
  | back prev jne ih =>
    simp only [Inside] at ih ⊢
    rw [ih.2,Nat.mod_eq_of_lt span] at jne
    rw [ih.2]
    exact ⟨by omega,Nat.mod_eq_of_lt (by omega)⟩

/-- A local write belongs to an existing ordinary region of the
    corresponding compiler-spill layout. The coordinates here are
    local stack coordinates, already biased by 65,536. -/
def accepts (f : Layout) (r : Band) : Bool :=
  !r.stack || f.other.any (fun o => contained o r.window)

def Extends (f : Layout) (rs : List Band) : Prop :=
  ∀ c ∈ f.cells, ∀ writes : List (Span × Store),
    (∀ a ∈ writes, allowedWrite f c a.1 ∨
      ∃ r ∈ rs, r.stack = true ∧ ∃ x, visits r x ∧ a.1 = ⟨x,x+r.width⟩) →
    ∀ old : Store, ∀ i, Inside c.slot i →
      (writes.foldl (fun x a => putRange a.1 a.2 x) old) i = old i

theorem extend {f : Layout} {rs : List Band}
    (pass : Covers rs) (ok : layoutOK f = true)
    (admitRows : rs.all (accepts f) = true) : Extends f rs := by
  intro c mem writes valid old i held
  apply preserves_bytes ok c mem writes _ old i held
  intro a present
  rcases valid a present with h | ⟨r,active,isStack,start,hit,eq⟩
  · exact h
  have bound := List.all_eq_true.mp admitRows r active
  simp only [accepts,isStack,Bool.not_true,Bool.false_or,List.any_eq_true] at bound
  obtain ⟨o,other,window⟩ := bound
  simp only [contained,decide_eq_true_eq] at window
  refine Or.inl ⟨o,other,?_⟩
  rw [eq]
  intro b byte
  simp only [Inside] at byte
  have h := (pass r active start hit (b-start) (by omega)).2
  rw [Nat.add_sub_of_le byte.1] at h
  unfold Inside at h ⊢
  omega

/-- Reserved intervals can include a live context, incoming return
    address, saves, outgoing argument slots and a child stack. -/
def avoids (reserved : List Span) (r : Band) : Bool :=
  !r.stack || reserved.all (separate r.window)

def PreservesReserved (reserved : List Span) (rs : List Band) : Prop :=
  ∀ p ∈ reserved, ∀ i, Inside p i → ∀ updates : List Update,
    (∀ a ∈ updates, a.band ∈ rs ∧ a.band.stack = true ∧ visits a.band a.start) →
    ∀ old, (updates.foldl apply old) i = old i

theorem protected_writes {reserved : List Span} {rs : List Band}
    (pass : Covers rs) (safe : rs.all (avoids reserved) = true) :
    PreservesReserved reserved rs := by
  intro p mem i byte updates valid old
  apply preserves pass updates i _ old
  intro u hu
  obtain ⟨present,isStack,hit⟩ := valid u hu
  have good := List.all_eq_true.mp safe u.band present
  simp only [avoids,isStack,Bool.not_true,Bool.false_or,List.all_eq_true] at good
  exact ⟨present,hit,fun h => separate_avoids (good p mem) h byte⟩

/-- A recursive call keeps the same seen-array base. Its child index view
    starts delta bytes beyond the current array of four-byte indices. -/
structure Slice where
  pc : Nat
  parent : Nat
  delta : Nat
  child : Nat

def sliceOK (e : Slice) : Bool :=
  decide (2 ≤ e.parent ∧ e.parent ≤ 131 ∧ 0 < e.child ∧ e.child < e.parent ∧
          e.delta % 4 = 0 ∧ e.delta / 4 + e.child ≤ e.parent ∧
          ((e.pc = 0x7bf ∧ e.delta = 4*(e.parent/2) ∧ e.child = e.parent-e.parent/2) ∨
           (e.pc = 0x85b ∧ e.delta = 0 ∧ e.child = e.parent/2)))

inductive Leaf (edges : List Slice) (xs : Nat → Nat) : Nat → Nat → Nat → Prop where
  | one (i : Nat) : Leaf edges xs i 1 (xs i)
  | descend {i k : Nat} {e : Slice} (edge : e ∈ edges)
      (child : Leaf edges xs (i+e.delta/4) e.child k) :
      Leaf edges xs i e.parent k

def SafeLeaves (edges : List Slice) : Prop :=
  ∀ xs : Nat → Nat, ∀ n : Nat, n ≤ 131 →
    (∀ i, i < n → xs i < 131) →
    ∀ i count k, i + count ≤ n → Leaf edges xs i count k → k < 131

theorem index_bounds {edges : List Slice} (valid : edges.all sliceOK = true) :
    SafeLeaves edges := by
  intro xs n _ values i count k bound deriv
  induction deriv with
  | one j => exact values j (by omega)
  | descend edge child ih =>
    have ok := List.all_eq_true.mp valid _ edge
    simp only [sliceOK,decide_eq_true_eq] at ok
    apply ih
    omega

/-- Service ordinal, second public input (if needed), output length. -/
abbrev Shape := Nat × Nat × Nat

structure Request where
  caller : Nat
  pc : Nat
  args : Shape

def Routed (tested : List Shape) (calls : List Request) : Prop :=
  ∀ c ∈ calls, c.args ∈ tested

theorem routes {tested : List Shape} {calls : List Request}
    (pass : calls.all (fun c => decide (c.args ∈ tested)) = true) :
    Routed tested calls := by
  intro c present
  exact of_decide_eq_true (List.all_eq_true.mp pass c present)

#print axioms routes

#print axioms extend
#print axioms protected_writes
#print axioms index_bounds

#print axioms certificate
#print axioms relocated
#print axioms permitted
#print axioms preserves
#print axioms clear_bounds

end Chord.C90.Trace.Ranges
