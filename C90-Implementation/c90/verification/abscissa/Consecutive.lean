import Exceptional
import Ladder

/-! Interpretation of the ladder registers as integer multiples.
    The bits in the tail are in descending significance order. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective

variable {p : ℕ} [Fact p.Prime] {A B n d : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {D : XP p} {g : G}

structure Parameters (C : Chart A B G) (n d : ZMod p) : Prop where
  two : (2 : ZMod p) ≠ 0
  curve : regular A
  co : B ≠ 0
  law : Secants C
  constants : ratio A n d

def PairRep (C : Chart A B G) (g : G) (k : ℕ) (R : XP p × XP p) :=
  Rep C R.1 (k • g) ∧ Rep C R.2 ((k+1) • g)

def index (k : ℕ) : List Bool → ℕ
  | [] => k
  | b::bs => index (k*2+b.toNat) bs

def parity (k : ℕ) := decide (k%2=1)

variable (setup : Parameters C n d) (base : Rep C D g)

include setup base in
theorem initial_pair : PairRep C g 1 (D,dbl n d D) := by
  refine ⟨?_,doubling setup.two setup.curve setup.co setup.constants base⟩
  rw [one_nsmul]
  exact base

include setup base in
theorem consecutive_add (hn : D.1 ≠ 0) (hd : D.2 ≠ 0) {k : ℕ} {R : XP p × XP p}
    (pair : PairRep C g k R) :
    Rep C (addDiff D R.1 R.2) ((k*2+1) • g) := by
  have delta : Rep C D (((k+1) • g) - k • g) := by
    rw [add_nsmul,one_nsmul,add_sub_cancel_left]
    exact base
  rw [symm_diff,show k*2+1 = (k+1)+k by omega,add_nsmul]
  exact differential_correct setup.two setup.curve setup.co setup.law hn hd delta pair.2 pair.1

include setup base in
theorem tick_rep (hn : D.1 ≠ 0) (hd : D.2 ≠ 0) {k : ℕ} {R : XP p × XP p}
    (pair : PairRep C g k R) (bit : Bool) :
    PairRep C g (k*2+bit.toNat) (tick n d D R bit) := by
  have left := doubling setup.two setup.curve setup.co setup.constants pair.1
  have right := doubling setup.two setup.curve setup.co setup.constants pair.2
  have mid := consecutive_add setup base hn hd pair
  rw [← mul_nsmul] at left right
  cases bit
  · exact ⟨left,mid⟩
  · rw [show (k+1)*2 = k*2+1+1 by omega] at right
    exact ⟨mid,right⟩

include setup base in
theorem run_rep (hn : D.1 ≠ 0) (hd : D.2 ≠ 0) (bits : List Bool)
    {k : ℕ} {R : XP p × XP p} (pair : PairRep C g k R) :
    PairRep C g (index k bits) (bits.foldl (tick n d D) R) := by
  induction bits generalizing k R with
  | nil => exact pair
  | cons b tail ih =>
    rw [List.foldl_cons,index]
    exact ih (tick_rep setup base hn hd pair b)

include setup base in
theorem raw_rep (hn : D.1 ≠ 0) (hd : D.2 ≠ 0) (tail : List Bool) :
    PairRep C g (index 1 tail) (tail.foldl (tick n d D) (D,dbl n d D)) :=
  run_rep setup base hn hd tail (initial_pair setup base)

theorem reduce_parity (k : ℕ) (kill : (2:ℕ) • g = 0) :
    k • g = (k%2) • g := by
  calc
    _ = (k%2+2*(k/2)) • g := by rw [Nat.mod_add_div]
    _ = _ := by rw [add_nsmul,mul_nsmul,kill,smul_zero,add_zero]

include base in
theorem fallback (co : B ≠ 0) (hx : D.1 = 0) (k : ℕ) :
    Rep C (if parity k then D else (1,0)) (k • g) := by
  rw [reduce_parity k (base.killed_by_two co hx),parity]
  rcases Nat.mod_two_eq_zero_or_one k with z|o
  · simpa only [z,zero_smul,decide_false,if_false] using unit_infinity C
  · simpa only [o,one_smul,decide_true,if_true] using base

include setup base in
/-- All input forms, including infinity and zero abscissa. A bit list
    describes a positive scalar because the leading one is implicit. -/
theorem multiple_rep (tail : List Bool) (odd : Bool) (correct : odd = parity (index 1 tail)) :
    let out := multiple n d D tail odd
    out.2 = true ∧ Rep C out.1 (index 1 tail • g) := by
  refine ⟨(multiple_success setup.two setup.curve setup.constants base.valid tail odd).2,?_⟩
  by_cases hd : D.2 = 0
  · have eq := base.z_zero.mp hd
    simpa [multiple,hd,eq] using base
  by_cases hn : D.1 = 0
  · simpa only [multiple,if_neg hd,if_pos hn,correct] using
      fallback base setup.co hn (index 1 tail)
  simpa only [multiple,if_neg hd,if_neg hn] using (raw_rep setup base hn hd tail).1

include setup base in
theorem scalar_zero_test (tail : List Bool) :
    (multiple n d D tail (parity (index 1 tail))).1.2 = 0 ↔ index 1 tail • g = 0 :=
  (multiple_rep setup base tail _ rfl).2.z_zero

#print axioms initial_pair
#print axioms consecutive_add
#print axioms tick_rep
#print axioms run_rep
#print axioms raw_rep
#print axioms reduce_parity
#print axioms fallback
#print axioms multiple_rep
#print axioms scalar_zero_test
end Chord.Abscissa
