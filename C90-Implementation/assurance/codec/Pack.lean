import Pop
import Bridge
/-! Relate the byte loops to the Chord packet and byte specification. -/
namespace Chord.ByteOps
open ChordWire Chord.Concrete
variable {h s n : Nat}

theorem append_code (b : Nat) (x v : Nat) (pos : 0 < b) (fits : b*x + v < 256^n) :
    append b (encode n x) v = encode n (b*x+v) := by
  have sm := Nat.le_trans (Nat.le_mul_of_pos_left x pos) (Nat.le_add_right (b*x) v)
  have read := decode_encode n x (Nat.lt_of_le_of_lt sm fits)
  rw [append_exact]
  · rw [read,length_encode]
  · rw [read,length_encode]
    exact fits

def packMessage (n : Nat) (m : Msg h) := append (h+1) (encode n m.1.val) m.2.val

theorem message (m : Msg h) (cap : (h+1)*(h+1) ≤ 256^n) :
    packMessage n m = encode n ((h+1)*m.1.val + m.2.val) :=
  append_code _ _ _ (Nat.succ_pos _) (Nat.lt_of_lt_of_le (append_bound m.1.isLt m.2.isLt) cap)

def pack (n : Nat) (p : Packet h s) :=
  let b := h+1
  let a := append b (encode n p.1.val) p.2.1.val
  let x := append b a p.2.2.1.val
  append b x p.2.2.2.val

theorem packing (p : Packet h s) (cap : limit h s ≤ 256^n) :
    pack n p = encode n (join p) := by
  have one := append_bound p.1.isLt p.2.1.isLt
  have two := append_bound one p.2.2.1.isLt
  have three := append_bound two p.2.2.2.isLt
  have step (x : Nat) : x ≤ (h+1)*x := Nat.le_mul_of_pos_left x (Nat.succ_pos _)
  have c := Nat.le_trans (step ((h+1)*((h+1)*s))) cap
  have d := Nat.le_trans (step ((h+1)*s)) c
  simp only [pack,join]
  rw [append_code _ _ _ (Nat.succ_pos _) (Nat.lt_of_lt_of_le one d),
    append_code _ _ _ (Nat.succ_pos _) (Nat.lt_of_lt_of_le two c),
    append_code _ _ _ (Nat.succ_pos _) (Nat.lt_of_lt_of_le three cap)]

def high (b : Nat) (bs : Bytes) := (pop b bs).1
def digit (b : Nat) (bs : Bytes) := (pop b bs).2

theorem high_number (b : Nat) (bs : Bytes) (pos : 0 < b) :
    decode (high b bs) = decode bs / b := by
  rw [high,pop_value b bs pos]
  exact decode_encode _ _ (Nat.lt_of_le_of_lt (Nat.div_le_self _ _) (decode_bound _))

theorem digit_number (b : Nat) (bs : Bytes) (pos : 0 < b) :
    digit b bs = decode bs % b := by rw [digit,pop_value b bs pos]

/-- Three pops in the order y, x, sender. The last quotient is the salt. -/
def unpack (h s : Nat) (bs : Bytes) : Option (Packet h s) :=
  let b := h+1
  let xs := high b bs
  let vs := high b xs
  let r := decode (high b vs)
  if ok : r < s then
    some (⟨r,ok⟩, lowDigit h (digit b vs), lowDigit h (digit b xs), lowDigit h (digit b bs))
  else none

theorem unpacking (h s : Nat) (bs : Bytes) :
    unpack h s bs = Concrete.split h s (decode bs) := by
  simp only [unpack,Concrete.split,digit_number _ _ (Nat.succ_pos _),
    high_number _ _ (Nat.succ_pos _),lowDigit,Nat.mod_mod]

theorem packed_valid (p : Packet h s) (cap : limit h s ≤ 256^n) :
    unpack h s (pack n p) = some p := by
  rw [unpacking,packing p cap,decode_encode _ _ (Nat.lt_of_lt_of_le (join_bound p) cap),split_join]

theorem parsed_canonical (p : Packet h s) (bs : Bytes) (ok : unpack h s bs = some p) :
    decode bs < limit h s ∧ encode bs.length (join p) = bs := by
  rw [unpacking] at ok
  have eq := join_split _ p ok
  rw [← eq]
  exact ⟨join_bound p,by rw [eq,encode_decode]⟩

def parse (h s n : Nat) (valid : Digit h → Bool) (bs : Bytes) : Option (Packet h s) := do
  if bs.length ≠ n then none else
    let p ← unpack h s bs
    if valid p.2.1 then some p else none

theorem parse_spec (h s n : Nat) (valid : Digit h → Bool) (bs : Bytes) :
    parse h s n valid bs = (codec h s n valid).parse bs := by
  by_cases len : bs.length = n
  · by_cases bound : decode bs < limit h s
    · simp [parse,len,unpacking,codec,ChordWire.read,bound]
    · have failed : unpack h s bs = none := by
        cases e : unpack h s bs with
        | none => rfl
        | some p => exact (bound (parsed_canonical p bs e).1).elim
      simp [parse,len,failed,codec,ChordWire.read,bound]
  · simp [parse,len,codec,ChordWire.read]

def implementation (h s n : Nat) (valid : Digit h → Bool) : Codec h s Bytes where
  pack := pack n
  parse := parse h s n valid

theorem codec_spec (valid : Digit h → Bool) (cap : limit h s ≤ 256^n) :
    implementation h s n valid = codec h s n valid := by
  have a : (pack n : Packet h s → Bytes) = (fun q => encode n (join q)) :=
    funext (fun p => packing p cap)
  have b := funext (parse_spec h s n valid)
  rw [implementation,a,b]
  rfl

#print axioms message
#print axioms packing
#print axioms high_number
#print axioms digit_number
#print axioms unpacking
#print axioms packed_valid
#print axioms parsed_canonical
#print axioms parse_spec
#print axioms codec_spec
end Chord.ByteOps
