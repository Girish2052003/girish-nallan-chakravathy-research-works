import Std
/-! Fixed-width unsigned big-endian integers used in Chord. -/
namespace ChordWire

abbrev Byte := Fin 256
abbrev Bytes := List Byte

def encode : Nat → Nat → Bytes
  | 0, _ => []
  | w+1,x => encode w (x/256) ++ [⟨x%256, Nat.mod_lt _ (by decide)⟩]

def decode (bs : Bytes) := bs.foldl (fun x b => 256*x+b.val) 0

def read (w limit : Nat) (bs : Bytes) : Option Nat :=
  if bs.length = w ∧ decode bs < limit then some (decode bs) else none

theorem length_encode (w x : Nat) : (encode w x).length = w := by
  induction w generalizing x with
  | zero => rfl
  | succ w ih => simp [encode,ih]

theorem decode_append (bs : Bytes) (b : Byte) :
    decode (bs ++ [b]) = 256 * decode bs + b.val := by
  simp only [decode,List.foldl_append,List.foldl_cons,List.foldl_nil]

theorem decode_encode (w x : Nat) (bound : x < 256^w) :
    decode (encode w x) = x := by
  induction w generalizing x with
  | zero =>
    rw [Nat.pow_zero] at bound
    rw [show x = 0 by omega]
    rfl
  | succ w ih =>
    rw [Nat.pow_succ] at bound
    rw [encode,decode_append,ih _ ((Nat.div_lt_iff_lt_mul (by decide)).mpr bound)]
    exact Nat.div_add_mod x 256

theorem encode_decode (bs : Bytes) : encode bs.length (decode bs) = bs := by
  have inv (xs : Bytes) : encode xs.length (decode xs.reverse) = xs.reverse := by
    induction xs with
    | nil => rfl
    | cons b xs ih =>
      rw [List.reverse_cons,List.length_cons,encode,decode_append,
        Nat.mul_add_div (by decide : 0 < 256), Nat.div_eq_of_lt b.isLt, Nat.add_zero, ih]
      apply congrArg (fun z => xs.reverse ++ [z])
      apply Fin.ext
      dsimp
      rw [
        Nat.mul_add_mod,Nat.mod_eq_of_lt b.isLt]
  simpa using inv bs.reverse

theorem append_bound {k b n x : Nat} (high : n < k) (low : x < b) :
    b*n+x < b*k := by
  calc
    _ < b*n+b := Nat.add_lt_add_left low _
    _ = b*(n+1) := (Nat.mul_succ _ _).symm
    _ ≤ _ := Nat.mul_le_mul_left _ high

theorem decode_bound (bs : Bytes) : decode bs < 256^bs.length := by
  have h (xs : Bytes) : decode xs.reverse < 256^xs.length := by
    induction xs with
    | nil => exact Nat.zero_lt_one
    | cons b xs ih =>
      rw [List.reverse_cons,decode_append,List.length_cons,Nat.pow_succ,Nat.mul_comm _ 256]
      exact append_bound ih b.isLt
  simpa using h bs.reverse

theorem read_encode {w x L : Nat} (bound : x < L) (fits : L ≤ 256^w) :
    read w L (encode w x) = some x := by
  simp [read, length_encode, decode_encode w x (Nat.lt_of_lt_of_le bound fits),bound]

theorem canonical {w L : Nat} {bs : Bytes} {x : Nat} (ok : read w L bs = some x) :
    x < L ∧ encode w x = bs := by
  unfold read at ok
  split at ok
  · rename_i h
    obtain ⟨len,range⟩ := h
    rw [← Option.some.inj ok, ← len]
    exact ⟨range,encode_decode _⟩
  · contradiction

#print axioms length_encode
#print axioms decode_encode
#print axioms encode_decode
#print axioms decode_bound
#print axioms read_encode
#print axioms canonical
end ChordWire
