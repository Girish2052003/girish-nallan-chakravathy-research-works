import WordBits
import Consecutive

/-! Bridge from whole scalar arrays to the leading-one ladder. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective Chord.C90.Limbs Chord.C90.Montgomery

namespace Words

namespace Fits
theorem unique {x k k' : ℕ} (a : Fits x k) (b : Fits x k') : k = k' := by
  rcases a with ⟨zero,e⟩|⟨j,e,lo,hi⟩ <;> rcases b with ⟨zero',e'⟩|⟨j',e',lo',hi'⟩
  · omega
  · have := Nat.pow_pos (n := j') (by decide : 0 < 2)
    omega
  · have := Nat.pow_pos (n := j) (by decide : 0 < 2)
    omega
  · have upper : j < j'+1 := by
      by_contra miss
      have := Nat.pow_le_pow_right (by decide : 0 < 2) (show j'+1 ≤ j by omega)
      omega
    have lower : j' < j+1 := by
      by_contra miss
      have := Nat.pow_le_pow_right (by decide : 0 < 2) (show j+1 ≤ j' by omega)
      omega
    omega

end Fits

def digit (k i : ℕ) := decide (k / 2^i % 2 = 1)

def descending (read : ℕ → Bool) : ℕ → List Bool
  | 0 => []
  | j+1 => read j :: descending read j

def tail (k : ℕ) := descending (digit k) (wordBits k - 1)

theorem index_read (k start count : ℕ) :
    index start (descending (digit k) count) = start*2^count + k%2^count := by
  induction count generalizing start with
  | zero => simp [descending,index,Nat.mod_one]
  | succ j ih =>
    rw [descending,index,ih,Nat.pow_succ,Nat.mod_mul,digit]
    rcases Nat.mod_two_eq_zero_or_one (k/2^j) with z|o
    · simp [z,Nat.mul_assoc,Nat.mul_comm 2 (2^j)]
    · simp [o,Nat.add_mul,Nat.mul_assoc,Nat.mul_comm 2 (2^j)]
      omega

theorem tail_correct {k : ℕ} (pos : 0 < k) : index 1 (tail k) = k := by
  rcases word_bounds k with ⟨h,_⟩|⟨m,e,lo,hi⟩
  · omega
  have high : k / 2^m = 1 := Nat.div_eq_of_lt_le (by simpa using lo)
    (by simpa only [Nat.pow_succ,Nat.mul_comm] using hi)
  rw [tail,index_read,e,Nat.add_sub_cancel,Nat.one_mul]
  have z := Nat.div_add_mod k (2^m)
  rw [high,Nat.mul_one] at z
  exact z

variable {b : ℕ} {xs : List ℕ}

theorem count_exact (ok : good (2^b) xs) : bits b xs = wordBits (number (2^b) xs) :=
  (bit_bounds ok).unique (word_bounds _)

theorem count_zero (ok : good (2^b) xs) : bits b xs = 0 ↔ number (2^b) xs = 0 := by
  rcases bit_bounds ok with ⟨e,f⟩|⟨j,e,lo,_⟩
  · exact iff_of_true f e
  · have : 0 < 2^j := Nat.pow_pos (by decide)
    omega

theorem tail_from_array (width : 0 < b) (ok : good (2^b) xs) :
    descending (get b xs) (bits b xs - 1) = tail (number (2^b) xs) := by
  have reader : get b xs = digit (number (2^b) xs) := funext (get_exact width ok)
  rw [reader,count_exact ok,tail]

theorem parity_from_array (width : 0 < b) (ok : good (2^b) xs) :
    get b xs 0 = parity (number (2^b) xs) := by
  rw [get_exact width ok,Nat.pow_zero,Nat.div_one,parity]

#print axioms index_read
#print axioms tail_correct
#print axioms count_exact
#print axioms count_zero
#print axioms tail_from_array
#print axioms parity_from_array
namespace Fits
#print axioms unique
end Fits
end Words

variable {p : ℕ} [Fact p.Prime] {A B n d : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {D : XP p} {g : G}
variable {b k : ℕ} {xs : List ℕ}

/-- An early return on zero length has no projective result. -/
def call (n d : ZMod p) (D : XP p) (b : ℕ) (xs : List ℕ) :=
  if Words.bits b xs = 0 then none
  else some (multiple n d D (Words.descending (Words.get b xs) (Words.bits b xs - 1))
    (Words.get b xs 0))

/-- The projective result for positive k. Nothing relies on its
    value at k=0, for which the source returns before the ladder. -/
def evaluate (n d : ZMod p) (D : XP p) (k : ℕ) :=
  (multiple n d D (Words.tail k) (parity k)).1

theorem call_none (n d : ZMod p) (D : XP p) (ok : good (2^b) xs) :
    call n d D b xs = none ↔ number (2^b) xs = 0 := by
  simp [call,Words.count_zero ok]

variable (setup : Parameters C n d) (base : Rep C D g)

include setup base in
theorem evaluate_rep (pos : 0 < k) :
    (multiple n d D (Words.tail k) (parity k)).2 = true ∧
      Rep C (evaluate n d D k) (k • g) := by
  have h := multiple_rep setup base (Words.tail k) (parity k) (by rw [Words.tail_correct pos])
  dsimp only at h
  rw [Words.tail_correct pos] at h
  exact h

include setup base in
theorem positive_call (width : 0 < b) (ok : good (2^b) xs) (val : number (2^b) xs = k)
    (pos : 0 < k) :
    call n d D b xs = some (evaluate n d D k,true) ∧ Rep C (evaluate n d D k) (k • g) := by
  have r := evaluate_rep setup base pos
  have nz : Words.bits b xs ≠ 0 := fun h =>
    (Nat.ne_of_gt pos) (val.symm.trans ((Words.count_zero ok).mp h))
  rw [call,if_neg nz,Words.tail_from_array width ok,Words.parity_from_array width ok,val]
  exact ⟨congrArg some (Prod.ext rfl r.1),r.2⟩

#print axioms call_none
#print axioms evaluate_rep
#print axioms positive_call
end Chord.Abscissa
