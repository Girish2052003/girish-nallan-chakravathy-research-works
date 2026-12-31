import Append
/-! Quotient bytes from eight conditional subtractions, most significant
    bit first. The remainder is carried from one byte to the next. -/
namespace Chord.ByteOps
open ChordWire

def next (b q r bit : Nat) : Nat × Nat :=
  let t := 2*r + bit
  if t < b then (2*q,t) else (2*q+1,t-b)

theorem shift_bound {b r bit : Nat} (rem : r < b) (digit : bit < 2) :
    2*r + bit < 2*b := by omega

theorem next_ok (b q r bit : Nat) (rem : r < b) (digit : bit < 2) :
    (next b q r bit).1 ≤ 2*q+1 ∧ (next b q r bit).2 < b ∧
    b*(next b q r bit).1 + (next b q r bit).2 = 2*(b*q+r)+bit := by
  have sm := shift_bound rem digit
  have h : b*(2*q) = 2*(b*q) := by ac_rfl
  simp only [next]
  split <;> simp only [Nat.mul_add b (2*q),Nat.mul_one,h] <;> omega

/-- State after the leading k bits. The C loop uses k from zero to eight. -/
def leading (b r : Nat) (a : Byte) : Nat → Nat × Nat
  | 0 => (0,r)
  | k+1 =>
    let s := leading b r a k
    next b s.1 s.2 ((a.val/2^(7-k))%2)

theorem leading_ok (b r : Nat) (a : Byte) (k : Nat) (rem : r < b) (ke : k ≤ 8) :
    (leading b r a k).1 < 2^k ∧ (leading b r a k).2 < b ∧
    b*(leading b r a k).1 + (leading b r a k).2 = 2^k*r + a.val/2^(8-k) := by
  induction k with
  | zero =>
    have u : a.val/2^(8-0) = 0 := Nat.div_eq_of_lt a.isLt
    simp [leading,u,Nat.div_eq_of_lt (by exact a.isLt : a.val < 256),rem]
  | succ k ih =>
    obtain ⟨q,h,e⟩ := ih (by omega)
    have f := next_ok b (leading b r a k).1 (leading b r a k).2
      ((a.val/2^(7-k))%2) h (by omega)
    rw [leading,Nat.pow_succ]
    refine ⟨by exact Nat.lt_of_le_of_lt f.1 (by omega), f.2.1, ?_⟩
    rw [f.2.2,e,show 8-(k+1)=7-k by omega,show 8-k=(7-k)+1 by omega,
      Nat.pow_succ 2 (7-k),← Nat.div_div_eq_div_mul, Nat.mul_add,
      Nat.mul_comm (2^k) 2,Nat.mul_assoc 2, Nat.add_assoc,Nat.div_add_mod]

def divideByte (b r : Nat) (a : Byte) : Byte × Nat :=
  (low (leading b r a 8).1,(leading b r a 8).2)

theorem byte_ok (b r : Nat) (a : Byte) (rem : r < b) :
    (divideByte b r a).2 < b ∧
    b*(divideByte b r a).1.val + (divideByte b r a).2 = 256*r + a.val := by
  obtain ⟨q,h,e⟩ := leading_ok b r a 8 rem (by decide)
  refine ⟨h,?_⟩
  change b*((leading b r a 8).1%256)+(leading b r a 8).2 = _
  rw [Nat.mod_eq_of_lt q,e]
  change 256*r + a.val/1 = _
  rw [Nat.div_one]

def divide (b : Nat) : Nat → Bytes → Bytes × Nat
  | r,[] => ([],r)
  | r,a::as =>
    let t := divideByte b r a
    let s := divide b t.2 as
    (t.1::s.1,s.2)

theorem decode_cons (a : Byte) (as : Bytes) :
    decode (a::as) = 256^as.length*a.val + decode as := by
  have go (bs : Bytes) :
      decode (a::bs.reverse) = 256^bs.length*a.val + decode bs.reverse := by
    induction bs with
    | nil => simp [decode]
    | cons b bs ih =>
      rw [List.reverse_cons,← List.cons_append,decode_append,ih,decode_append,
        List.length_cons,Nat.pow_succ,Nat.mul_add,Nat.add_assoc]
      ac_rfl
  simpa only [List.reverse_reverse,List.length_reverse] using go as.reverse

theorem divide_ok (b r : Nat) (as : Bytes) (rem : r < b) :
    (divide b r as).1.length = as.length ∧ (divide b r as).2 < b ∧
    b*decode (divide b r as).1 + (divide b r as).2 = 256^as.length*r + decode as := by
  induction as generalizing r with
  | nil => simp [divide,decode,rem]
  | cons a as ih =>
    obtain ⟨h,e⟩ := byte_ok b r a rem
    obtain ⟨len,range,f⟩ := ih _ h
    simp only [divide,List.length_cons,len,range,true_and]
    rw [decode_cons,decode_cons,len,Nat.mul_add,Nat.add_assoc,f,
      Nat.mul_left_comm b,← Nat.add_assoc,← Nat.mul_add,e,Nat.mul_add,Nat.pow_succ]
    ac_rfl

def pop (b : Nat) (as : Bytes) := divide b 0 as

private theorem quotient_remainder {b q r x : Nat} (rem : r < b) (eq : b*q+r=x) :
    q = x/b ∧ r = x%b := by
  rw [← eq, Nat.mul_add_div (by omega : 0 < b),Nat.div_eq_of_lt rem,Nat.add_zero,
    Nat.mul_add_mod,Nat.mod_eq_of_lt rem]
  exact ⟨rfl,rfl⟩

theorem pop_value (b : Nat) (as : Bytes) (pos : 0 < b) :
    pop b as = (encode as.length (decode as/b),decode as%b) := by
  obtain ⟨len,h,e⟩ := divide_ok b 0 as pos
  rw [Nat.mul_zero,Nat.zero_add] at e
  obtain ⟨u,v⟩ := quotient_remainder h e
  rw [← u,← v,← len,encode_decode]
  rfl

theorem pop_append (b : Nat) (acc : Bytes) (v : Nat) (small : v < b)
    (bound : b*decode acc+v < 256^acc.length) :
    pop b (append b acc v) = (acc,v) := by
  have pos : 0 < b := by omega
  rw [pop_value b _ pos,append_length,append_exact b acc v bound,decode_encode _ _ bound,
    Nat.mul_add_div pos,Nat.div_eq_of_lt small,Nat.add_zero,
    Nat.mul_add_mod,Nat.mod_eq_of_lt small,encode_decode]

#print axioms shift_bound
#print axioms next_ok
#print axioms leading_ok
#print axioms byte_ok
#print axioms divide_ok
#print axioms pop_value
#print axioms pop_append
end Chord.ByteOps
