import Std

/-! SHAKE256 lane representations in shake.c. The words of a pair
    contain only their low 32 bits. No ideal-oracle claim is involved. -/
namespace Chord.C90.Lanes
abbrev Word := BitVec 32

def half (x y : Word) (r : Nat) := (x <<< r) ||| (y >>> (32-r))

/-- Computing in a wider unsigned long and keeping 32 bits has the same
    value as computing directly on the two halves. -/
theorem wide (x y : Word) (r w : Nat) (hw : 32 ≤ w) :
    (((x.setWidth w <<< r) ||| (y.setWidth w >>> (32-r))).setWidth 32) = half x y r := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [half, BitVec.getLsbD_setWidth, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft,
    BitVec.getLsbD_ushiftRight, decide_eq_true hi, decide_eq_true (show i < w by omega),
    Bool.true_and]
  by_cases h : 32-r+i < w
  · simp [h,show i-r < w by omega]
  · rw [BitVec.getLsbD_ge y _ (by omega : 32 ≤ 32-r+i)]
    simp [show i-r < w by omega]

theorem bit (x y : Word) (r i : Nat) (hi : i < 32) :
    (half x y r).getLsbD i =
    if i < r then y.getLsbD (32-r+i) else x.getLsbD (i-r) := by
  rw [half,BitVec.getLsbD_or,BitVec.getLsbD_shiftLeft,BitVec.getLsbD_ushiftRight]
  by_cases h : i < r
  · simp [h]
  · rw [BitVec.getLsbD_ge y _ (by omega : 32 ≤ 32-r+i)]
    simp [hi,h]

theorem half_zero (x y : Word) : half x y 0 = x := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp [bit x y 0 i hi]

def join (hi lo : Word) : BitVec 64 := hi ++ lo

def turn (hi lo : Word) (r : Nat) : BitVec 64 :=
  join (half hi lo r) (half lo hi r)

def rotate (hi lo : Word) (r : Nat) :=
  if 32 ≤ r then turn lo hi (r-32) else turn hi lo r

theorem rotate_exact (hi lo : Word) (r : Nat) (hr : r < 64) :
    rotate hi lo r = (join hi lo).rotateLeft r := by
  apply BitVec.eq_of_getLsbD_eq
  intro i h
  simp only [rotate,turn,join,BitVec.getLsbD_rotateLeft, Nat.mod_eq_of_lt hr,
    decide_eq_true h, Bool.true_and]
  by_cases a : 32 ≤ r <;> by_cases b : i < 32 <;> by_cases c : i < r <;>
    simp only [a,b,c,if_true,if_false,decide_true,decide_false, Bool.cond_true,
      Bool.cond_false,BitVec.getLsbD_append] <;>
    (first | rw [bit _ _ _ i (by omega)] | rw [bit _ _ _ (i-32) (by omega)]) <;>
    split <;> split <;> first | omega | congr 1 <;> omega

theorem xor_exact (a b c d : Word) :
    join (a ^^^ c) (b ^^^ d) = join a b ^^^ join c d := by
  apply BitVec.eq_of_getLsbD_eq
  intro i _
  simp only [join,BitVec.getLsbD_append,BitVec.getLsbD_xor]
  split <;> rfl

theorem chi_exact (a b c d e f : Word) :
    join (a ^^^ (~~~c &&& e)) (b ^^^ (~~~d &&& f)) =
      join a b ^^^ (~~~(join c d) &&& join e f) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i h
  simp only [join,BitVec.getLsbD_append,BitVec.getLsbD_xor,BitVec.getLsbD_and,
    BitVec.getLsbD_not,decide_eq_true h,Bool.true_and]
  by_cases b : i < 32
  · simp [b]
  · simp [b,show i-32 < 32 by omega]

#print axioms wide
#print axioms bit
#print axioms half_zero
#print axioms rotate_exact
#print axioms xor_exact
#print axioms chi_exact
end Chord.C90.Lanes

namespace Chord.C90.Lanes

def dest (i : Nat) := i/5 + 5*((2*(i%5) + 3*(i/5))%5)

theorem destination_bound (x y : Nat) (hx : x < 5) (hy : y < 5) :
    dest (x+5*y) = y + 5*((2*x+3*y)%5) ∧ dest (x+5*y) < 25 := by
  unfold dest
  rw [Nat.add_mul_div_left _ _ (by decide : 0 < 5), Nat.div_eq_of_lt hx, Nat.zero_add,
      Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt hx]
  omega

/-- Each of the 25 destination lanes is written exactly once. -/
theorem permutation : ((List.range 25).map dest).Nodup ∧
    (List.range 25).all (fun i => ((List.range 25).map dest).contains i) = true := by
  decide +kernel

/-- Byte offset in a 136-byte rate block. The pointer in half_at uses
    quotient by eight, and bit two selects the upper half. -/
theorem rate_address (i : Nat) (ok : i < 136) :
    i/8 < 17 ∧ 8*(i%4) ≤ 24 ∧ 8*(i%8) = (if i%8 ≥ 4 then 32 else 0) + 8*(i%4) := by
  split <;> omega

#print axioms destination_bound
#print axioms permutation
#print axioms rate_address
end Chord.C90.Lanes
