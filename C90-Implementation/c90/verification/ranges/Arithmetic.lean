import Windows

/-! Arithmetic lemmas for the lifted register and alignment operations.
The byte offsets below use the same endianness-independent x86 integer
and address arithmetic as the range tables. -/
namespace Chord.C90.Trace.Ranges

abbrev W := BitVec 64

/-- A displacement may wrap before the final base is applied. -/
theorem affine_add (base offset delta : W) :
    (base+offset)+delta = base+(offset+delta) := by
  exact BitVec.add_assoc ..

theorem affine_sub (base offset delta : W) :
    (base+offset)-delta = base+(offset-delta) := by
  rw [BitVec.sub_eq_iff_eq_add,BitVec.add_assoc,BitVec.sub_add_cancel]

/-- Difference of two offsets at the same origin. This rule does not
    compare pointers from unrelated origins or infer an unsigned order. -/
theorem same_origin (base x y : W) :
    (base+x)-(base+y) = x-y := by
  rw [BitVec.sub_eq_iff_eq_add,BitVec.add_comm base y,← BitVec.add_assoc,
      BitVec.sub_add_cancel,BitVec.add_comm]

theorem same_origin_zero (base x y : W) :
    (base+x)-(base+y) = 0 ↔ x=y := by
  rw [same_origin]
  rw [BitVec.sub_eq_iff_eq_add,show (0 : W) + y = y from BitVec.zero_add y]

theorem low (x : W) : (x &&& 7).toNat = x.toNat % 8 := by
  rw [BitVec.toNat_and]
  exact Nat.and_two_pow_sub_one_eq_mod x.toNat 3

theorem high (x : W) :
    (x &&& 0xfffffffffffffff8).toNat = x.toNat-x.toNat%8 := by
  rw [BitVec.toNat_and]
  change x.toNat &&& 0xfffffffffffffff8 = x.toNat-x.toNat%8
  have div : (x.toNat &&& 0xfffffffffffffff8) / 8 = x.toNat/8 := by
    change (x.toNat &&& 0xfffffffffffffff8) / 2^3 = x.toNat/8
    rw [Nat.and_div_two_pow]
    change (x.toNat/8 &&& (2^61-1)) = x.toNat/8
    apply Nat.and_two_pow_sub_one_of_lt_two_pow
    have := x.isLt
    omega
  have rem : (x.toNat &&& 0xfffffffffffffff8) % 8 = 0 := by
    change (x.toNat &&& 0xfffffffffffffff8) % 2^3 = 0
    rw [Nat.and_mod_two_pow]
    exact Nat.and_zero _
  omega

/-- In a 64-bit AND with -8 only the three low bits of the sum
    contribute to how far the offset must be decreased. -/
theorem round_down (base offset : W) :
    ((base+offset) &&& 0xfffffffffffffff8) =
      base+(offset-(((base &&& 7)+offset) &&& 7)) := by
  rw [← affine_sub]
  apply BitVec.eq_of_toNat_eq
  rw [high,BitVec.toNat_sub,low,BitVec.toNat_add,BitVec.toNat_add,low]
  omega

theorem align_next (base : W) :
    ((base+8) &&& 0xfffffffffffffff8) = base+(8-(base &&& 7)) := by
  rw [← affine_sub]
  apply BitVec.eq_of_toNat_eq
  rw [high,BitVec.toNat_sub,low,BitVec.toNat_add]
  rw [show (8 : W).toNat = 8 by rfl]
  omega

/-- For an object with residue r, the rounded start of the REP
    destination is 8-r bytes from the base. The count calculation uses a
    negative pointer difference reduced to ECX, a 32-bit ADD and SHR 3. -/
def qwords (r n : Nat) := ((2^32-(8-r)+n) % 2^32) / 8

theorem qwords_eq {r n : Nat} (residue : r < 8) (lo : 8 ≤ n) (hi : n < 2^32) :
    qwords r n = (n-(8-r))/8 := by
  unfold qwords
  rw [show 2^32-(8-r)+n = n-(8-r)+2^32 by omega,
      Nat.add_mod_right,Nat.mod_eq_of_lt (by omega)]

theorem rep_bytes {r n j b : Nat} (residue : r < 8) (lo : 8 ≤ n)
    (hi : n < 2^32) (step : j < qwords r n) (byte : b < 8) :
    8-r+8*j+b < n := by
  rw [qwords_eq residue lo hi] at step
  omega

/-- The selected word is nonzero and BSR returns an index b in the
    active width. XOR by 31 computes the complement in the low five bits. -/
theorem leading_complement (b : Nat) (small : b < 32) :
    b ^^^ 31 = 31-b := by
  have all : ∀ i : Fin 32, i.val ^^^ 31 = 31-i.val := by decide +kernel
  exact all ⟨b,small⟩

theorem scan_words {w i b : Nat} (width : w = 16 ∨ w = 32)
    (limb : i < (1030+w-1)/w) (bit : b < w) :
    let a := (i*w+(w+31)) % 2^32
    let x := (a-(b ^^^ 31)) % 2^32
    (b ^^^ 31) ≤ a ∧ x / w = i+1 ∧ x / w ≤ (1030+w-1)/w := by
  rw [leading_complement b (by omega)]
  rcases width with rfl | rfl <;> dsimp <;>
    rw [Nat.mod_eq_of_lt (by omega),Nat.mod_eq_of_lt (by omega)] <;> omega

/-- Model the two outcomes of the byte test in the validation scan.
    i is the next source index, k the number of initialized entries. -/
inductive Filled : Nat → Nat → (Nat → Nat) → Prop where
  | start (x : Nat → Nat) : Filled 0 0 x
  | skip {i k x} (prev : Filled i k x) : Filled (i+1) k x
  | take {i k x} (prev : Filled i k x) :
      Filled (i+1) (k+1) (fun j => if j=k then i else x j)

theorem initialized {n k : Nat} {xs : Nat → Nat} (init : Filled n k xs) :
    k ≤ n ∧ ∀ j, j < k → xs j < n := by
  induction init with
  | start => simp
  | skip prev ih =>
    refine ⟨by omega, fun j h => ?_⟩
    exact Nat.lt_succ_of_lt (ih.2 j h)
  | @take i k x prev ih =>
    refine ⟨by omega, fun j h => ?_⟩
    dsimp only
    split
    · omega
    · exact Nat.lt_succ_of_lt (ih.2 j (by omega))

def Indexed (edges : List Slice) : Prop :=
  ∀ n k xs, Filled n k xs → n ≤ 131 →
    ∀ index, Leaf edges xs 0 k index → index < 131

theorem checked_indices {edges : List Slice} (pass : SafeLeaves edges) :
    Indexed edges := by
  intro n k xs ready limit index hit
  obtain ⟨len,values⟩ := initialized ready
  apply pass xs k (by omega) _ 0 k index (by omega) hit
  intro j hj
  exact Nat.lt_of_lt_of_le (values j hj) limit

#print axioms affine_add
#print axioms affine_sub
#print axioms same_origin
#print axioms same_origin_zero
#print axioms low
#print axioms high
#print axioms round_down
#print axioms align_next
#print axioms qwords_eq
#print axioms rep_bytes
#print axioms leading_complement
#print axioms scan_words
#print axioms initialized
#print axioms checked_indices
end Chord.C90.Trace.Ranges
