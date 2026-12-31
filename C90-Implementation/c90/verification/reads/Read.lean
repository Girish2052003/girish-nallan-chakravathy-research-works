import Arithmetic

/-! Address containment for explicit loads, source spans and
stack reads. A row is relative to a single region. Stack offsets
are biased by 65536 relative to the function entry stack pointer. -/
namespace Chord.C90.Trace.Reads
open Chord.C90.Trace.Ranges

structure Fetch where
  pc : Nat
  region : Span
  part : Span
  first : Nat
  last : Nat
  width : Nat
  align : Bool
  residue : Nat

def checked (f : Fetch) : Bool :=
  decide (f.region.lo ≤ f.part.lo ∧ f.part.lo ≤ f.first ∧
          f.first ≤ f.last ∧ 0 < f.width ∧ f.last + f.width ≤ f.part.hi ∧
          f.part.hi ≤ f.region.hi ∧
          (f.align = true → (f.residue + f.first) % 16 = 0))

def Admits (f : Fetch) (base start : Nat) : Prop :=
  f.first ≤ start ∧ start ≤ f.last ∧
  base + f.region.hi ≤ 2^64 ∧
  (f.align = true → base % 16 = f.residue ∧ start % 16 = f.first % 16)

def Bounded (rows : List Fetch) : Prop :=
  ∀ r ∈ rows, ∀ base start, Admits r base start →
    (r.align = true → (base+start) % 16 = 0) ∧
    ∀ b, b < r.width →
      Inside r.part (start+b) ∧ Inside r.region (start+b) ∧
      (base+start+b) % 2^64 = base+start+b

theorem verify {rows : List Fetch} (ok : rows.all checked = true) : Bounded rows := by
  intro r hr base start hit
  have good := List.all_eq_true.mp ok r hr
  simp only [checked,decide_eq_true_eq] at good
  unfold Admits at hit
  constructor
  · intro aligned
    have := hit.2.2.2 aligned
    have := good.2.2.2.2.2.2 aligned
    omega
  · intro b byte
    unfold Inside
    exact ⟨by omega,by omega,Nat.mod_eq_of_lt (by omega)⟩

/-- JA skips the load on an out-of-range unsigned 32-bit index.
In the inlined version, the compare and fallthrough guard that
iteration only. No assumption about the incoming exponent is needed. -/
theorem guarded_word {i shift w capacity last : Nat}
    (mode : (shift = 4 ∧ w = 2 ∧ capacity = 130 ∧ last = 0x40f) ∨
            (shift = 5 ∧ w = 4 ∧ capacity = 132 ∧ last = 0x41f))
    (enter : ¬last < i % 2^32) :
    ∀ b, b < w → w * ((i%2^32) >>> shift) + b < capacity := by
  intro b byte
  rw [Nat.shiftRight_eq_div_pow]
  rcases mode with ⟨rfl,rfl,rfl,rfl⟩ | ⟨rfl,rfl,rfl,rfl⟩ <;> omega

/-- An invocation with a view onto part of the initialized array of
indices, starting at an element offset, not a byte offset. -/
inductive View (edges : List Slice) (k : Nat) : Nat → Nat → Prop where
  | root : View edges k 0 k
  | descend {i : Nat} {e : Slice} (edge : e ∈ edges)
      (parent : View edges k i e.parent) : View edges k (i+e.delta/4) e.child

theorem view_range {edges : List Slice} (good : edges.all sliceOK = true)
    {k i count : Nat} (path : View edges k i count) : i + count ≤ k := by
  induction path with
  | root => omega
  | descend edge parent ih =>
    have ok := List.all_eq_true.mp good _ edge
    simp only [sliceOK,decide_eq_true_eq] at ok
    omega

def IndexSafe (edges : List Slice) : Prop :=
  ∀ (n k : Nat) (xs : Nat → Nat), Filled n k xs → n ≤ 131 →
    ∀ (i count : Nat), View edges k i count →
      ∀ j, j < count →
        xs (i+j) < n ∧ xs (i+j) < 131 ∧
        ∀ b, b < 4 →
          4*(i+j)+b < 4*k ∧
          4+4*xs (i+j)+b < 4+4*n ∧
          4+4*xs (i+j)+b < 528

/-- Both product loops and the leaf can dereference a selected
prime. Every four-byte index belongs to the initialized prefix,
its corresponding four-byte prime is in the active table, and
the single-byte seen entry is within the profile count. -/
theorem all_indices {edges : List Slice} (good : edges.all sliceOK = true) :
    IndexSafe edges := by
  intro n k xs ready cap i count path j inView
  have reach := view_range good path
  have val := (initialized ready).2 (i+j) (by omega)
  exact ⟨val,by omega,fun _ _ => by omega⟩

/-- Necessary remainders for the vector tails never reached in
these production profiles. The first is the length of the prefix
preceding salt, the second is the ciphertext comparison width, and
the third is the count of action remainders. -/
theorem skipped_tails {ct salt count : Nat}
    (profile : (ct = 250 ∧ salt = 438 ∧ count = 75) ∨
               (ct = 374 ∧ salt = 665 ∧ count = 104) ∨
               (ct = 498 ∧ salt = 894 ∧ count = 131)) :
    let prefixBytes := ct - (salt+7)/8
    prefixBytes % 16 < 8 ∧ prefixBytes % 8 ≤ 3 ∧ ct % 8 ≤ 6 ∧ count % 8 ≤ 3 := by
  rcases profile with ⟨rfl,rfl,rfl⟩ | ⟨rfl,rfl,rfl⟩ | ⟨rfl,rfl,rfl⟩ <;> decide

#print axioms verify
#print axioms guarded_word
#print axioms view_range
#print axioms all_indices
#print axioms skipped_tails

end Chord.C90.Trace.Reads
