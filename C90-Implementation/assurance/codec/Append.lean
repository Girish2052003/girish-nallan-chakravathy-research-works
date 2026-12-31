import Wire
/-! Schoolbook byte accumulator, least significant digit first internally. -/
namespace Chord.ByteOps
open ChordWire

def low (x : Nat) : Byte := ⟨x%256, Nat.mod_lt _ (by decide)⟩
def carry (x : Nat) : Byte := low (x/256)

def mulAdd (a : Byte) (b : Nat) (x c : Byte) : Nat := a.val*(b%256) + x.val + c.val

theorem tight (a : Byte) (b : Nat) (x c : Byte) : mulAdd a b x c ≤ 65535 := by
  have t := Nat.mul_le_mul (show a.val ≤ 255 by omega) (show b%256 ≤ 255 by omega)
  unfold mulAdd
  omega

theorem carry_ok (a : Byte) (b : Nat) (x c : Byte) :
    (carry (mulAdd a b x c)).val = mulAdd a b x c / 256 := by
  have := tight a b x c
  apply Nat.mod_eq_of_lt
  omega

theorem digit_pair (a : Byte) (b : Nat) (x c : Byte) :
    (low (mulAdd a b x c)).val + 256*(carry (mulAdd a b x c)).val = mulAdd a b x c := by
  rw [carry_ok]
  exact Nat.mod_add_div _ _

def little : Bytes → Nat
  | [] => 0
  | d::ds => d.val + 256*little ds

theorem little_be (ds : Bytes) : little ds = decode ds.reverse := by
  induction ds with
  | nil => rfl
  | cons d ds ih => rw [little, List.reverse_cons,decode_append,ih,Nat.add_comm]

theorem little_reverse (ds : Bytes) : little ds.reverse = decode ds := by
  rw [little_be,List.reverse_reverse]

/-- At each step b is the remaining multiplier, hence b % 256 is
    the current byte. After the last byte, b = 0 and only carry remains. -/
def row (a : Byte) : Nat → Byte → Bytes → Bytes
  | _,_,[] => []
  | b,c,x::xs =>
    let t := mulAdd a b x c
    low t :: row a (b/256) (carry t) xs

theorem row_length (a : Byte) (b : Nat) (c : Byte) (xs : Bytes) :
    (row a b c xs).length = xs.length := by
  induction xs generalizing b c with
  | nil => rfl
  | cons x xs ih => simp only [row,List.length_cons,ih]

theorem exhausted (a x c : Byte) : mulAdd a 0 x c = x.val+c.val := by simp [mulAdd]

private theorem regroup (a : Byte) (b : Nat) (x c : Byte) (xs : Bytes) :
    mulAdd a b x c + 256*(little xs + a.val*(b/256)) =
      little (x::xs) + a.val*b + c.val := by
  have e : a.val*(b%256) + 256*(a.val*(b/256)) = a.val*b := by
    rw [Nat.mul_left_comm 256 a.val,← Nat.mul_add,Nat.mod_add_div]
  rw [little,← e,Nat.mul_add 256]
  unfold mulAdd
  ac_rfl

theorem row_value (a : Byte) (b : Nat) (c : Byte) (xs : Bytes) :
    ∃ lost, little (row a b c xs) + 256^xs.length*lost = little xs + a.val*b + c.val := by
  induction xs generalizing b c with
  | nil => exact ⟨a.val*b+c.val, by simp [row,little]⟩
  | cons x xs ih =>
    let t := mulAdd a b x c
    obtain ⟨lost,h⟩ := ih (b/256) (carry t)
    refine ⟨lost,?_⟩
    rw [row,little,List.length_cons,Nat.pow_succ,Nat.mul_comm _ 256,Nat.mul_assoc 256,
      Nat.add_assoc,← Nat.mul_add,h]
    change (low t).val + 256*(little xs + a.val*(b/256)+(carry t).val) = _
    rw [Nat.add_comm _ (carry t).val,Nat.mul_add,← Nat.add_assoc,digit_pair]
    exact regroup _ _ _ _ _

/-- After row i the lowest remaining byte is final. All later rows
    start one byte higher. The initial carry for each new row is zero. -/
def rows (b : Nat) : Bytes → Bytes → Bytes
  | [],xs => xs
  | _::_,[] => []
  | a::as,x::xs =>
    let t := mulAdd a b x 0
    low t :: rows b as (row a (b/256) (carry t) xs)

theorem rows_length (b : Nat) (as xs : Bytes) : (rows b as xs).length = xs.length := by
  induction as generalizing xs with
  | nil => rfl
  | cons a as ih => cases xs <;> simp only [rows,List.length_cons,ih,row_length]

theorem rows_value (b : Nat) (as xs : Bytes) :
    ∃ lost, little (rows b as xs) + 256^xs.length*lost = little xs + b*little as := by
  induction as generalizing xs with
  | nil => exact ⟨0, by simp [rows,little]⟩
  | cons a as ih =>
    cases xs with
    | nil => exact ⟨b*little (a::as), by simp [rows,little]⟩
    | cons x xs =>
      let t := mulAdd a b x 0
      let ys := row a (b/256) (carry t) xs
      obtain ⟨u,hu⟩ := ih ys
      have len : ys.length = xs.length := row_length _ _ _ _
      rw [len] at hu
      obtain ⟨v,hv⟩ := row_value a b 0 (x::xs)
      change (low t).val + 256*little ys + 256^(xs.length+1)*v =
        little (x::xs) + a.val*b + 0 at hv
      refine ⟨u+v,?_⟩
      change (low t).val + 256*little (rows b as ys) + 256^(xs.length+1)*(u+v) =
        little (x::xs) + b*little (a::as)
      rw [Nat.mul_add _ u v,← Nat.add_assoc, Nat.add_assoc (low t).val,
        Nat.pow_succ,Nat.mul_comm _ 256,Nat.mul_assoc 256,← Nat.mul_add 256,hu,
        Nat.mul_add 256 (little ys),← Nat.add_assoc]
      rw [Nat.pow_succ,Nat.mul_comm _ 256,Nat.add_zero] at hv
      rw [Nat.add_right_comm, hv, show little (a::as) = a.val + 256*little as by rfl,Nat.mul_add]
      ac_rfl

/-- Initial out contains the right-aligned v, padded with zero bytes. -/
def append (b : Nat) (acc : Bytes) (v : Nat) : Bytes :=
  (rows b acc.reverse (encode acc.length v).reverse).reverse

theorem append_length (b : Nat) (acc : Bytes) (v : Nat) :
    (append b acc v).length = acc.length := by
  simp only [append,List.length_reverse,rows_length,length_encode]

theorem append_value (b : Nat) (acc : Bytes) (v : Nat) :
    decode (append b acc v) = (v%256^acc.length + b*decode acc)%256^acc.length := by
  have trunc (w u : Nat) : decode (encode w u) = u%256^w := by
    induction w generalizing u with
    | zero => simp [encode,decode,Nat.mod_one]
    | succ w ih =>
      rw [encode,decode_append,ih,Nat.pow_succ]
      have r := Nat.div_add_mod (u%(256^w*256)) 256
      rw [Nat.mod_mul_left_mod,Nat.mod_mul_left_div_self] at r
      exact r
  obtain ⟨lost,h⟩ := rows_value b acc.reverse (encode acc.length v).reverse
  rw [List.length_reverse,length_encode,little_reverse,little_reverse,trunc] at h
  rw [← h,Nat.add_mul_mod_self_left,append,← little_be,Nat.mod_eq_of_lt]
  have z := decode_bound (append b acc v)
  rw [append_length,append,← little_be] at z
  exact z

theorem append_exact (b : Nat) (acc : Bytes) (v : Nat)
    (bound : b*decode acc+v < 256^acc.length) :
    append b acc v = encode acc.length (b*decode acc+v) := by
  have h := encode_decode (append b acc v)
  rw [append_length,append_value,Nat.mod_eq_of_lt (by omega : v < 256^acc.length),
    Nat.add_comm,Nat.mod_eq_of_lt bound] at h
  exact h.symm

#print axioms tight
#print axioms carry_ok
#print axioms row_value
#print axioms rows_value
#print axioms append_length
#print axioms append_value
#print axioms append_exact
end Chord.ByteOps
