import AppendLoop

namespace Chord.C90.Radix
open ChordWire Chord.ByteOps

theorem read_before_last (xs : Bytes) (d : Byte) (j : Nat) (inside : j<xs.length) :
    readAt (xs++[d]) j=readAt xs j := by
  induction xs generalizing j with
  | nil => simp at inside
  | cons x xs ih =>
    cases j with
    | zero => rfl
    | succ k =>
      simp only [List.length_cons,Nat.succ_lt_succ_iff] at inside
      exact ih k inside

theorem next_low (xs : Bytes) (d : Byte) (i : Nat) (inside : i<xs.length) :
    lowRead (xs++[d]) (i+1) = lowRead xs i := by
  rw [lowRead,lowRead,List.length_append,List.length_singleton]
  rw [show xs.length+1-1-(i+1)=xs.length-1-i by omega]
  exact read_before_last xs d _ (by omega)

theorem encoded_low (n x i : Nat) (inside : i<n) :
    lowRead (encode n x) i = low (x/256^i) := by
  induction n generalizing x i with
  | zero => omega
  | succ n ih =>
    cases i with
    | zero =>
      rw [encode,lowRead,List.length_append,List.length_singleton,
        Nat.add_sub_cancel,Nat.sub_zero,read_here,Nat.pow_zero,Nat.div_one]
      rfl
    | succ i =>
      have lt : i<n := by omega
      rw [encode,next_low _ _ i (by rw [length_encode]; exact lt),ih _ _ lt,
          Nat.div_div_eq_div_mul,Nat.pow_succ,Nat.mul_comm 256]

theorem packed_low (n x i : Nat) (inside : i<n) :
    (lowRead (encode n x) i).val = (x >>> (8*i)) % 256 := by
  rw [encoded_low n x i inside,Nat.shiftRight_eq_div_pow,Nat.pow_mul]
  rfl

theorem equal_by_low (xs ys : Bytes) (len : xs.length=ys.length)
    (same : ∀ i, i<xs.length → lowRead xs i=lowRead ys i) :
    xs=ys := by
  apply List.ext_getElem len
  intro j jx jy
  have eq := same (xs.length-1-j) (by omega)
  rw [lowRead,lowRead,← len,show xs.length-1-(xs.length-1-j)=j by omega] at eq
  simpa only [readAt,List.getElem?_eq_getElem jx,List.getElem?_eq_getElem jy,
    Option.getD_some] using eq

theorem writer_exact {n x : Nat} {xs : Bytes} (len : xs.length=n)
    (same : ∀ i, i<n → (lowRead xs i).val=(x >>> (8*i)) % 256) :
    xs = encode n x := by
  apply equal_by_low _ _ (by rw [length_encode,len])
  intro i hi
  rw [len] at hi
  apply Fin.ext
  exact (same i hi).trans (packed_low n x i hi).symm

/-- Raw setup postconditions with no canonicality requirement on the
    original C words. The limb-to-byte rule fixes the multiplier and the
    rightmost bytes. The buffer prefix consists of n-m zeroes. -/
theorem setup_exact {m b v : Nat} {acc factor tail : Bytes}
    (fit : m≤acc.length) (fl : factor.length=m) (tl : tail.length=m)
    (fbytes : ∀ i, i<m → (lowRead factor i).val=(b >>> (8*i)) % 256)
    (vbytes : ∀ i, i<m → (lowRead tail i).val=(v >>> (8*i)) % 256) :
    runRows acc factor acc.length 0 (List.replicate (acc.length-m) 0 ++ tail) =
      bufferAppend m b acc v := by
  rw [writer_exact fl fbytes,writer_exact tl vbytes]
  exact append_buffer b v acc fit

theorem writer_value (n x : Nat) : decode (encode n x)=x%256^n := by
  induction n generalizing x with
  | zero => simp [encode,decode,Nat.mod_one]
  | succ n ih =>
    rw [encode,decode_append,ih,Nat.pow_succ]
    have div := Nat.div_add_mod (x%(256^n*256)) 256
    rw [Nat.mod_mul_left_mod,Nat.mod_mul_left_div_self] at div
    exact div

theorem writer_mod (n x : Nat) : encode n x=encode n (x%256^n) := by
  have work := encode_decode (encode n x)
  rw [length_encode,writer_value] at work
  exact work.symm

/-- The arithmetic after both input serializations, including digits
    outside the usual radix and results which overflow the byte buffer. -/
theorem arbitrary_append (m b v : Nat) (acc : Bytes) (fit : m≤acc.length) :
    decode (appendBytes m b acc v) =
      ((b%256^m)*decode acc + v%256^m)%256^acc.length := by
  have small := Nat.mod_lt v (Nat.pow_pos (by decide : 0<256) : 0<256^m)
  have room := Nat.pow_le_pow_right (by decide : 0<256) fit
  have eq : appendBytes m b acc v = Chord.ByteOps.append (b%256^m) acc (v%256^m) := by
    rw [append_buffer b v acc fit]
    simp only [bufferAppend,writer_value,Chord.ByteOps.append]
    rw [writer_mod m v,padded fit small]
  rw [eq,append_value,Nat.mod_eq_of_lt (by omega : v%256^m<256^acc.length),Nat.add_comm]

#print axioms writer_value
#print axioms writer_mod
#print axioms arbitrary_append
#print axioms read_before_last
#print axioms next_low
#print axioms encoded_low
#print axioms packed_low
#print axioms equal_by_low
#print axioms writer_exact
#print axioms setup_exact
end Chord.C90.Radix
