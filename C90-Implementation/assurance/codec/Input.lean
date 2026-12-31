import Buffer
import Transcript
/-! Input comparison and signed tape extraction for the C90 byte loops. -/
namespace Chord.ByteOps
open ChordWire Chord.Transcript

/-- U is one more than UINT_MAX. Every conforming unsigned int has
    at least 16 value bits, so U is a positive multiple of 512. -/
def borrow (U : Nat) (a b : Byte) (v : Nat) :=
  (((a.val+U-b.val-v)%U)/256)%2

theorem borrow_spec (k : Nat) (a b : Byte) (v : Nat) (bit : v ≤ 1) :
    borrow (512*(k+1)) a b v = if a.val < b.val+v then 1 else 0 := by
  let u := 512*(k+1)
  have cut (x : Nat) : ((x%u)/256)%2 = x%512/256 := by
    have e := Nat.mod_mul_left_div_self (x%u) 256 2
    rw [show 2*256=512 by decide,Nat.mod_mod_of_dvd _ (Nat.dvd_mul_right 512 (k+1))] at e
    exact e.symm
  have eq : a.val+512*(k+1)-b.val-v = a.val+512-b.val-v + 512*k := by omega
  rw [borrow,cut,eq,Nat.add_mul_mod_self_left]
  split <;> omega

def below (U : Nat) : Bytes → Bytes → Nat
  | a::as,b::bs => borrow U a b (below U as bs)
  | _,_ => 0

private theorem cmp_step {x y a b w : Nat} (xa : x < w) (yb : y < w) :
    w*a+x < w*b+y ↔ a < b + (if x < y then 1 else 0) := by
  by_cases lt : a < b
  · have h := Nat.mul_le_mul_left w lt
    rw [Nat.mul_succ] at h
    split <;> omega
  by_cases gt : b < a
  · have h := Nat.mul_le_mul_left w gt
    rw [Nat.mul_succ] at h
    split <;> omega
  have e : a=b := by omega
  rw [e]
  split <;> omega

theorem below_spec (k : Nat) (as bs : Bytes) (len : as.length = bs.length) :
    below (512*(k+1)) as bs = if decode as < decode bs then 1 else 0 := by
  induction as generalizing bs with
  | nil => cases bs <;> simp_all [below]
  | cons a as ih =>
    cases bs with
    | nil => simp at len
    | cons b bs =>
      have l : as.length = bs.length := Nat.succ.inj len
      have u := decode_bound as
      rw [l] at u
      rw [below,ih bs l,borrow_spec _ _ _ _ (by split <;> omega),decode_cons,decode_cons,l]
      simp only [cmp_step u (decode_bound bs)]

def fromRight : Bytes → Nat → Nat
  | [],_ => 0
  | d::_,0 => d.val
  | _::ds,i+1 => fromRight ds i

theorem selected_byte (ds : Bytes) (i : Nat) :
    fromRight ds i = (little ds / 256^i)%256 := by
  induction ds generalizing i with
  | nil => simp [fromRight,little]
  | cons d ds ih =>
    cases i with
    | zero => rw [fromRight,Nat.pow_zero,Nat.div_one,(multiplier_digit d ds).1]
    | succ i =>
      rw [fromRight,ih,Nat.pow_succ,Nat.mul_comm _ 256,← Nat.div_div_eq_div_mul,
        (multiplier_digit d ds).2]

def selected (bs : Bytes) (j : Nat) :=
  (fromRight bs.reverse (j/8)/2^(j%8))%2

theorem selected_bit (bs : Bytes) (j : Nat) :
    selected bs j = (decode bs / 2^j)%2 := by
  have cut : 2*2^(j%8) ∣ 256 := by
    have e : 2*2^(j%8) = 2^(j%8+1) := by rw [Nat.pow_succ,Nat.mul_comm]
    rw [e]
    exact Nat.pow_dvd_pow 2 (show j%8+1 ≤ 8 by omega)
  have pick (x : Nat) : ((x%256)/2^(j%8))%2 = (x/2^(j%8))%2 := by
    rw [← Nat.mod_mul_left_div_self,Nat.mod_mod_of_dvd _ cut,Nat.mod_mul_left_div_self]
  have e : 256^(j/8)*2^(j%8) = 2^j := by
    rw [show 256=2^8 by decide,← Nat.pow_mul,← Nat.pow_add,Nat.div_add_mod]
  rw [selected,selected_byte,little_reverse,pick,Nat.div_div_eq_div_mul,e]

def collect (bs : Bytes) (offset : Nat) : Nat → Nat
  | 0 => 0
  | j+1 => collect bs offset j + 2^j * selected bs (offset+j)

theorem collected (bs : Bytes) (offset count : Nat) :
    collect bs offset count = (decode bs/2^offset)%2^count := by
  induction count with
  | zero => rw [collect,Nat.pow_zero,Nat.mod_one]
  | succ j ih =>
    rw [collect,ih,selected_bit,Nat.pow_add,← Nat.div_div_eq_div_mul,Nat.pow_succ,
      Nat.mul_comm (2^j) 2]
    have h := Nat.mod_add_div ((decode bs / 2^offset) % (2 * 2^j)) (2^j)
    rw [Nat.mod_mul_left_mod,Nat.mod_mul_left_div_self] at h
    exact h

theorem signed_nibble (bs : Bytes) (salt i : Nat) :
    (↑(collect bs (salt+4*i) 4) : Int)-8 = exponent (decode bs/2^salt) i := by
  rw [collected,Nat.pow_add,Nat.pow_mul,← Nat.div_div_eq_div_mul]
  rfl

theorem nibble_range (bs : Bytes) (salt i : Nat) :
    -8 ≤ (↑(collect bs (salt+4*i) 4) : Int)-8 ∧
    (↑(collect bs (salt+4*i) 4) : Int)-8 ≤ 7 := by
  rw [signed_nibble]
  exact signed_range _ _

theorem signed_tape (bs : Bytes) (salt i count : Nat) (inside : i < count) :
    (↑(collect bs (salt+4*i) 4) : Int)-8 = exponent (tape count salt (decode bs)) i := by
  rw [signed_nibble]
  have e : 16^count = 16^(count-i-1)*16*16^i := by
    rw [← Nat.pow_succ,← Nat.pow_add,show count-i-1+1+i = count by omega]
  unfold exponent tape
  rw [e,Nat.mod_mul_left_div_self,Nat.mod_mul_left_mod]

theorem index_bound (n salt count i j : Nat)
    (room : salt + 4*count ≤ 8*n) (inTape : i < count) (inNibble : j < 4) :
    (salt + 4*(count-1-i) + j)/8 < n ∧
    n-1-(salt + 4*(count-1-i) + j)/8 < n := by omega

#print axioms borrow_spec
#print axioms below_spec
#print axioms selected_byte
#print axioms selected_bit
#print axioms collected
#print axioms signed_nibble
#print axioms nibble_range
#print axioms signed_tape
#print axioms index_bound
end Chord.ByteOps
