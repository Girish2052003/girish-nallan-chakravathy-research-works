import Finalize
import Comparison

/-! Public validation inputs. The filtering model permits different
contents in unused array elements and arbitrary recursion depth. -/
namespace Chord.C90.Trace.Reads
open Chord.C90.Trace.Ranges Chord.C90.Montgomery Chord.C90.Limbs

def marked (n : Nat) (old : Nat → Nat) (hits : List Nat) (i : Nat) :=
  if i<n then if i ∈ hits then 1 else 0 else old i

theorem marked_start (n : Nat) (old : Nat → Nat) (i : Nat) :
    marked n old [] i = if i<n then 0 else old i := by
  simp [marked]

theorem marked_next {n j : Nat} (old : Nat → Nat) (hits : List Nat)
    (bound : j < n) (i : Nat) :
    marked n old (j::hits) i = if i=j then 1 else marked n old hits i := by
  by_cases eq : i = j
  · subst i
    simp [marked,bound]
  · simp [marked,eq]

theorem marked_same {n i : Nat} (old other : Nat → Nat) (hits : List Nat)
    (bound : i < n) : marked n old hits i = marked n other hits i := by
  simp [marked,bound]

def filterSlots (seen stale : Nat → Nat) : Nat → Nat × (Nat → Nat)
  | 0 => (0,stale)
  | i+1 =>
    let z := filterSlots seen stale i
    if seen i = 0 then (z.1+1, fun j => if j=z.1 then i else z.2 j)
    else z

theorem filled_slots (seen stale : Nat → Nat) (n : Nat) :
    Filled n (filterSlots seen stale n).1 (filterSlots seen stale n).2 := by
  induction n with
  | zero => exact Filled.start stale
  | succ i ih =>
    rw [filterSlots]
    split
    · exact Filled.take ih
    · exact Filled.skip ih

theorem filtered_same {a b : Nat → Nat} {n : Nat} (s t : Nat → Nat)
    (same : ∀ i, i < n → a i = b i) :
    (filterSlots a s n).1 = (filterSlots b t n).1 ∧
    ∀ j, j < (filterSlots a s n).1 →
      (filterSlots a s n).2 j = (filterSlots b t n).2 j := by
  induction n with
  | zero => simp [filterSlots]
  | succ i ih =>
    obtain ⟨len,agree⟩ := ih (fun k h => same k (by omega))
    rw [filterSlots,filterSlots]
    rw [same i (by omega)]
    split
    · dsimp only
      refine ⟨by omega,?_⟩
      intro j hj
      rw [← len]
      split
      · rfl
      · apply agree; omega
    · exact ⟨len,agree⟩

def readyArray (s : Store) (start n : Nat) (xs : Nat → Nat) :=
  ∀ j, j < n → little s (start+4*j) 4 = xs j

theorem coupled_indices {edges : List Slice} (pass : IndexSafe edges)
    {n : Nat} (small : n ≤ 131)
    (seenOld seenOther xs ys : Nat → Nat) (hits : List Nat)
    (n1 n2 : Nat) (x y : Nat → Nat)
    (scanA : filterSlots (marked n seenOld hits) xs n = (n1,x))
    (scanB : filterSlots (marked n seenOther hits) ys n = (n2,y)) :
    n1 = n2 ∧
    ∀ i count, View edges n1 i count → ∀ j, j < count →
      x (i+j) = y (i+j) ∧ x (i+j) < n ∧
      ∀ left right base, readyArray left base n1 x → readyArray right base n2 y →
        little left (base+4*i+4*j) 4 = little right (base+4*i+4*j) 4 := by
  have matched := filtered_same xs ys
    (n:=n) (fun _ bound => marked_same seenOld seenOther hits bound)
  have built := filled_slots (marked n seenOld hits) xs n
  rw [scanA] at built
  rw [scanA,scanB] at matched
  simp only at matched built
  refine ⟨matched.1,?_⟩
  intro i count path j inView
  have valid := pass n n1 x built small i count path j inView
  have room := (valid.2.2 0 (by decide)).1
  have h : i+j < n1 := by omega
  have eq := matched.2 _ h
  refine ⟨eq,valid.1,?_⟩
  intro left right base stored other
  rw [show base+4*i+4*j=base+4*(i+j) by omega,stored _ h,other _ (by omega),eq]

/-- Selection addresses for indices and seen bytes. Each selected
index body has the recorded slice length. Seen loads agree on the
active range, including the shorter two production counts. -/
structure ArrayUse where
  index : Nat
  pc : Nat
  start : Nat
  count : Nat
  width : Nat

def arrayOK (rows : List Fetch) (d : ArrayUse) :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ r.width = d.width ∧ (d.width=1 ∨ d.width=4) ∧
            r.part.lo = d.start ∧ r.part.hi = d.start+d.width*d.count ∧
            d.start ≤ r.first ∧ r.last+r.width ≤ r.part.hi ∧ d.count ≤ 131)

def ArrayUses (rows : List Fetch) (uses : List ArrayUse) :=
  ∀ d ∈ uses, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ j, r.first ≤ d.start+d.width*j → d.start+d.width*j ≤ r.last →
    r.width = d.width ∧ j < d.count ∧ j < 131

theorem array_uses {rows : List Fetch} {uses : List ArrayUse}
    (pass : uses.all (arrayOK rows) = true) : ArrayUses rows uses := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold arrayOK at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro j lo hi
    rcases ref.2.2.1 with width|width <;>
      rw [width] at ref hi ⊢ <;> omega

/-- Agreement between the final comparison windows and the existing
schoolbook squaring and scaling models for the verifier. -/
def boundOK (start n w : Nat) (rows : List Fetch) (d : Selection) :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ r.width = w ∧ r.part.lo = start ∧ r.part.hi = start+n ∧
            start ≤ r.first ∧ r.last + r.width ≤ start+n)

def ChecksValue (start n w : Nat) (rows : List Fetch) (items : List Selection)
    (source : List Nat → List Nat) (value : Nat → Nat) (condition : List Nat → Prop) :=
  ∀ d ∈ items, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ xs, good (256^w) xs → condition xs →
  ∀ s : Store, little s start n = number (256^w) (source xs) →
  ∀ off, r.first ≤ off → off ≤ r.last →
    little s off r.width = extract (value (number (256^w) xs)) (off-start) w

theorem checks_value {start n w : Nat} {rows : List Fetch} {items : List Selection}
    {source : List Nat → List Nat} {value : Nat → Nat} {condition : List Nat → Prop}
    (pass : items.all (boundOK start n w rows) = true)
    (expression : ∀ xs, good (256^w) xs → condition xs →
      number (256^w) (source xs) = value (number (256^w) xs)) :
    ChecksValue start n w rows items source value condition := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold boundOK at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro xs digits size s stored off lo hi
    rw [ref.2.1,← expression xs digits size,← stored,read_part (by omega),
        show start+(off-start)=off by omega]

theorem checks_target {start n w : Nat} {rows : List Fetch} {items : List Selection}
    (width : w = 2 ∨ w = 4) (pass : items.all (boundOK start n w rows) = true) :
    ChecksValue start n w rows items
      (fun xs => (scale (2^64) (256^w) 4 xs 0).1) (fun x => 4*x)
      (fun xs => 4 * number (256^w) xs < (256^w)^xs.length) := by
  refine checks_value pass ?_
  intro xs digits size
  have fits : 256^w * 256^w ≤ 2^64 := by rcases width with rfl|rfl <;> decide
  have large : 4 < 256^w := by rcases width with rfl|rfl <;> decide
  exact (scale_mod fits large digits).2.2.trans (Nat.mod_eq_of_lt size)

theorem checks_square {start n w : Nat} {rows : List Fetch} {items : List Selection}
    (width : w = 2 ∨ w = 4) (pass : items.all (boundOK start n w rows) = true) :
    ChecksValue start n w rows items (square (2^64) (256^w))
      (fun x => x*x) (fun _ => True) := by
  refine checks_value pass ?_
  intro xs digits _
  have fits : 256^w * 256^w ≤ 2^64 := by rcases width with rfl|rfl <;> decide
  exact (square_exact fits (by exact Nat.pow_pos (by decide)) digits).2.2

#print axioms checks_square
#print axioms marked_start
#print axioms marked_next
#print axioms marked_same
#print axioms filled_slots
#print axioms filtered_same
#print axioms coupled_indices
#print axioms array_uses
#print axioms checks_value
#print axioms checks_target
end Chord.C90.Trace.Reads
