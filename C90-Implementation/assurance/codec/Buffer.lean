import Pack
/-! Width, alignment and the salt range check in the byte buffer. -/
namespace Chord.ByteOps
open ChordWire Chord.Concrete

theorem decode_concat (xs ys : Bytes) :
    decode (xs ++ ys) = 256^ys.length * decode xs + decode ys := by
  induction xs with
  | nil => simp [decode]
  | cons x xs ih =>
    rw [List.cons_append,decode_cons,ih,List.length_append,Nat.pow_add,
      decode_cons,Nat.mul_add]
    ac_rfl

theorem zeros (n : Nat) : decode (List.replicate n 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => rw [List.replicate_succ,decode_cons,ih]; simp

theorem padded {m n x : Nat} (mn : m ≤ n) (fits : x < 256^m) :
    List.replicate (n-m) (0 : Byte) ++ encode m x = encode n x := by
  have inv := encode_decode (List.replicate (n-m) (0 : Byte) ++ encode m x)
  rw [decode_concat,zeros,decode_encode _ _ fits,Nat.mul_zero,Nat.zero_add,
    List.length_append,List.length_replicate,length_encode,Nat.sub_add_cancel mn] at inv
  exact inv.symm

def bufferAppend (m b : Nat) (acc : Bytes) (v : Nat) : Bytes :=
  let out := List.replicate (acc.length-m) (0 : Byte) ++ encode m v
  let multiplier := encode m b
  (rows (decode multiplier) acc.reverse out.reverse).reverse

theorem buffer_append {m b v : Nat} {acc : Bytes} (mn : m ≤ acc.length)
    (base : b < 256^m) (small : v < b) :
    bufferAppend m b acc v = append b acc v := by
  simp only [bufferAppend,padded mn (Nat.lt_trans small base),decode_encode _ _ base,append]

theorem multiplier_digit (d : Byte) (ds : Bytes) :
    little (d::ds) % 256 = d.val ∧ little (d::ds) / 256 = little ds := by
  rw [little,Nat.add_comm d.val,Nat.mul_add_mod,Nat.mod_eq_of_lt d.isLt,
    Nat.mul_add_div (by decide : 0 < 256), Nat.div_eq_of_lt d.isLt, Nat.add_zero]
  exact ⟨rfl,rfl⟩

theorem all_zero (bs : Bytes) : decode bs = 0 ↔ ∀ d ∈ bs, d.val = 0 := by
  induction bs with
  | nil => simp [decode]
  | cons a bs ih =>
    rw [decode_cons,Nat.add_eq_zero_iff,Nat.mul_eq_zero,ih]
    simp [Nat.ne_of_gt (Nat.pow_pos (by decide : 0 < 256) : 0 < 256^bs.length)]

/-- k is the retained bit count in the leading salt byte, with k = 8
    for a byte-aligned salt. The preceding bytes must all be zero. -/
theorem salt_check (pre : Bytes) (d : Byte) (ds : Bytes) (k : Nat) (small : k ≤ 8) :
    decode (pre ++ d::ds) < 2^(k+8*ds.length) ↔
      (∀ a ∈ pre, a.val = 0) ∧ d.val / 2^k = 0 := by
  have pos : 0 < 2^k := Nat.pow_pos (by decide)
  have lim : 2^k ≤ 256 := Nat.pow_le_pow_right (by decide : 0 < 2) small
  have bound := decode_bound ds
  have eq : decode (pre ++ d::ds) =
      256^ds.length * (256*decode pre + d.val) + decode ds := by
    rw [decode_concat,List.length_cons,Nat.pow_succ,decode_cons,Nat.mul_add]
    ac_rfl
  rw [eq,Nat.pow_add,Nat.pow_mul,show 2^8 = 256 by decide, ← all_zero,
    ← Nat.div_lt_iff_lt_mul (by exact Nat.pow_pos (by decide) : 0 < 256^ds.length),
    Nat.mul_add_div (by exact Nat.pow_pos (by decide) : 0 < 256^ds.length),
    Nat.div_eq_of_lt bound,Nat.add_zero]
  have z : d.val/2^k = 0 ↔ d.val < 2^k := by
    rw [← Nat.lt_one_iff,Nat.div_lt_iff_lt_mul pos,Nat.one_mul]
  rw [z]
  omega

variable {h s n : Nat} {Γ K : Type} (X : Action h Γ) (valid : Digit h → Bool)
  (complete : ∀ b, valid (public X b) = true) (cap : limit h s ≤ 256^n)
  (G : Msg h → Γ × Fin s) (H : Msg h → K) (a : Γ)

include complete cap in
theorem loop_agreement (m : Msg h) :
    decaps X (implementation h s n valid) G H a
      (encrypt X (implementation h s n valid) G (public X a) m) = some (H m) := by
  rw [codec_spec valid cap]
  exact honest_bytes X valid complete cap G H a m

include complete cap in
theorem loop_acceptance (bs : Bytes) (k : K) :
    decaps X (implementation h s n valid) G H a bs = some k ↔
      ∃ m, encrypt X (implementation h s n valid) G (public X a) m = bs ∧ H m = k := by
  rw [codec_spec valid cap]
  exact accepted_bytes X valid complete cap G H a bs k

#print axioms padded
#print axioms buffer_append
#print axioms multiplier_digit
#print axioms salt_check
#print axioms loop_agreement
#print axioms loop_acceptance
end Chord.ByteOps
