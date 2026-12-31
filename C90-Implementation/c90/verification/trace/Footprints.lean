import SpillLayout

namespace Chord.C90.Trace

/-- DF=0 and no address wrap, with the whole destination in the frame.
    A qword string operation writes eight consecutive bytes per step. -/
theorem repeated_byte (base count j b : Nat) (visit : j < count) (byte : b < 8) :
    Inside ⟨base,base+8*count⟩ (base+8*j+b) := by
  simp only [Inside]
  omega

theorem repeated_end (base count : Nat) (fits : base + 8*count < 2^64) :
    (base + 8*count) % 2^64 = base + 8*count :=
  Nat.mod_eq_of_lt fits

/-- Natural-number spelling of a fixed-width instruction result. -/
def word (w x : Nat) := x % 2^w

structure LaneStore where
  pc : Nat
  row : Nat
  half : Nat
  displacement : Nat → Nat

def laneOK (s : LaneStore) :=
  decide (∀ x : Fin 5,
    s.displacement x.val = 16*(s.row + 5*((2*x.val+3*s.row)%5)) + s.half ∧
    s.displacement x.val + 8 ≤ 400)

/-- The induction register is initialized at zero and the only back
    edge tests for equality with five after a 64-bit increment. -/
theorem lane_counter (x : Nat) (bound : x < 5) :
    word 64 (x+1) = x+1 ∧ (word 64 (x+1) ≠ 5 → word 64 (x+1) < 5) := by
  rw [word,Nat.mod_eq_of_lt (by omega)]
  omega

def LaneBounds (sites : List LaneStore) :=
  ∀ s ∈ sites, ∀ x : Nat, x < 5 →
    s.displacement x = 16*(s.row + 5*((2*x+3*s.row)%5)) + s.half ∧
    ∀ base b : Nat, b < 8 →
      Inside ⟨base,base+400⟩ (base + s.displacement x + b)

theorem lane_certificate {sites : List LaneStore}
    (pass : sites.all laneOK = true) : LaneBounds sites := by
  intro s mem x small
  have good := List.all_eq_true.mp pass s mem
  rw [laneOK,decide_eq_true_eq] at good
  obtain ⟨eq,room⟩ := good ⟨x,small⟩
  refine ⟨eq,?_⟩
  intro base b byte
  change s.displacement x + 8 ≤ 400 at room
  simp only [Inside]
  omega

#print axioms repeated_byte
#print axioms repeated_end
#print axioms lane_counter
#print axioms lane_certificate
end Chord.C90.Trace

namespace Chord.C90.Trace
structure PairStore where
  pc : Nat
  base : Nat
  stride : Nat
  offset : Nat
  size : Nat

def pairOK (s : PairStore) :=
  decide ((s.stride = 132 ∨ s.stride = 130) ∧ s.offset+s.size ≤ s.stride)

/-- RBX starts at zero. ADD RBX,stride is followed by a comparison
    with twice the stride. Both iterations address one whole number. -/
theorem pair_counter (n r : Nat) (width : n = 132 ∨ n = 130) (input : r=0 ∨ r=n) :
    word 64 (r+n) = r+n ∧ (word 64 (r+n) = 2*n ↔ r=n) ∧
    (word 64 (r+n) ≠ 2*n → word 64 (r+n) = n) := by
  rw [word,Nat.mod_eq_of_lt (by omega)]
  omega

def PairBounds (sites : List PairStore) :=
  ∀ s ∈ sites, ∀ r b : Nat, (r=0 ∨ r=s.stride) → b < s.size →
    Inside ⟨s.base,s.base+2*s.stride⟩ (s.base+r+s.offset+b)

theorem pair_certificate {sites : List PairStore}
    (pass : sites.all pairOK = true) : PairBounds sites := by
  intro s mem r b phase byte
  have good := List.all_eq_true.mp pass s mem
  rw [pairOK,decide_eq_true_eq] at good
  simp only [Inside]
  omega

#print axioms pair_counter
#print axioms pair_certificate
end Chord.C90.Trace
