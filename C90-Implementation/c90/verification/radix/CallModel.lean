import Layouts

/-! Composition at the call sites. Validation is an input predicate and
    salt is supplied after masking. The order of the appends and pops
    is the order in chord.c. -/
namespace Chord.C90.Radix
open ChordWire Chord.Concrete Chord.ByteOps Chord.C90.Montgomery

def placed (m n x : Nat) : Bytes := List.replicate (n-m) (0 : Byte) ++ encode m x

def drawBound (m n b : Nat) := appendBytes m b (placed m n b) 0

def writeMessage {h : Nat} (m n : Nat) (msg : Msg h) :=
  appendBytes m (h+1) (placed m n msg.1.val) msg.2.val

def writePacket {h s : Nat} (m n : Nat) (q : Packet h s) :=
  let v := appendBytes m (h+1) (encode n q.1.val) q.2.1.val
  let x := appendBytes m (h+1) v q.2.2.1.val
  appendBytes m (h+1) x q.2.2.2.val

def readOne (U B : Nat) (base : List Nat) (data : Bytes) :=
  let out := popBytes U B base data
  (out.1,number B out.2)

def readPacket (U B : Nat) (base : List Nat) (h s : Nat) (data : Bytes) :
    Option (Packet h s) :=
  let y := readOne U B base data
  let x := readOne U B base y.1
  let v := readOne U B base x.1
  let salt := decode v.1
  if e : salt<s then
    some (⟨salt,e⟩,lowDigit h v.2,lowDigit h x.2,lowDigit h y.2)
  else none

def parsePacket (U B : Nat) (base : List Nat) (h s n : Nat)
    (valid : Digit h → Bool) (data : Bytes) : Option (Packet h s) := do
  if data.length ≠ n then none else
    let q ← readPacket U B base h s data
    if valid q.2.1 then some q else none

def loopCodec (U B : Nat) (base : List Nat) (h s m n : Nat)
    (valid : Digit h → Bool) : Codec h s Bytes where
  pack := writePacket m n
  parse := parsePacket U B base h s n valid

variable {U B h s m n b : Nat} {base : List Nat}

theorem square_bound (fit : m≤n) (size : b<256^m) (pos : 0<b)
    (cap : b*b<256^n) :
    drawBound m n b = encode n (b*b) ∧ decode (drawBound m n b)=b*b := by
  have room : m≤(encode n b).length := by rw [length_encode]; exact fit
  have test := cap
  rw [← Nat.add_zero (b*b)] at test
  have exactBytes : drawBound m n b = encode n (b*b) := by
    rw [drawBound,placed,padded fit size,append_model room size pos,
        append_code _ _ _ pos test,Nat.add_zero]
  exact ⟨exactBytes,by rw [exactBytes,decode_encode _ _ cap]⟩

theorem message_bytes (msg : Msg h) (fit : m≤n) (size : h+1<256^m)
    (cap : (h+1)*(h+1)≤256^n) :
    writeMessage m n msg=encode n ((h+1)*msg.1.val+msg.2.val) := by
  have room : m≤(encode n msg.1.val).length := by rw [length_encode]; exact fit
  rw [writeMessage,placed,padded fit (Nat.lt_trans msg.1.isLt size),
    append_model room size msg.2.isLt]
  exact ByteOps.message msg cap

theorem popped_message (msg : Msg h) (ctx : Base U B base)
    (radix : number B base=h+1) (fit : m≤n) (size : h+1<256^m)
    (cap : (h+1)*(h+1)≤256^n) :
    popBytes U B base (writeMessage m n msg) =
      (placed m n msg.1.val,limbs B base.length msg.2.val) := by
  have room : m≤(encode n msg.1.val).length := by rw [length_encode]; exact fit
  have xl := Nat.lt_trans msg.1.isLt size
  have x := Nat.lt_of_lt_of_le xl (Nat.pow_le_pow_right (by decide : 0<256) fit)
  have bound : number B base * decode (encode n msg.1.val) + msg.2.val <
      256^(encode n msg.1.val).length := by
    rw [radix,decode_encode _ _ x,length_encode]
    exact Nat.lt_of_lt_of_le (append_bound msg.1.isLt msg.2.isLt) cap
  rw [writeMessage,placed,padded fit xl]
  have result := full_roundtrip ctx room (by rw [radix]; exact size)
    (by rw [radix]; exact msg.2.isLt) bound
  rw [radix] at result
  exact result

theorem packet_bytes (q : Packet h s) (fit : m≤n) (size : h+1<256^m) :
    writePacket m n q=ByteOps.pack n q := by
  have room : m≤(encode n q.1.val).length := by rw [length_encode]; exact fit
  have one : m≤(ByteOps.append (h+1) (encode n q.1.val) q.2.1.val).length :=
    by rw [append_length]; exact room
  have two : m≤(ByteOps.append (h+1)
      (ByteOps.append (h+1) (encode n q.1.val) q.2.1.val) q.2.2.1.val).length :=
    by rw [append_length]; exact one
  simp only [writePacket,ByteOps.pack,append_model room size q.2.1.isLt,
    append_model one size q.2.2.1.isLt,append_model two size q.2.2.2.isLt]

theorem reads_one (ctx : Base U B base) (radix : number B base=h+1) (data : Bytes) :
    readOne U B base data=ByteOps.pop (h+1) data := by
  rw [← radix]
  exact (pop_model ctx data).2

theorem reads_packet (ctx : Base U B base) (radix : number B base=h+1)
    (s : Nat) (data : Bytes) :
    readPacket U B base h s data = ByteOps.unpack h s data := by
  simp only [readPacket,reads_one ctx radix,ByteOps.unpack,high,digit]

theorem parser_eq (ctx : Base U B base) (radix : number B base=h+1)
    (s n : Nat) (valid : Digit h → Bool) (data : Bytes) :
    parsePacket U B base h s n valid data=(codec h s n valid).parse data := by
  rw [← parse_spec h s n valid data]
  simp only [parsePacket,parse,reads_packet ctx radix]

theorem codec_eq (ctx : Base U B base) (radix : number B base=h+1)
    (fit : m≤n) (size : h+1<256^m) (capacity : limit h s≤256^n)
    (valid : Digit h → Bool) :
    loopCodec U B base h s m n valid=codec h s n valid := by
  have writer : (writePacket m n : Packet h s → Bytes)=fun q => encode n (join q) :=
    funext fun q => (packet_bytes q fit size).trans (packing q capacity)
  have reader := funext (parser_eq ctx radix s n valid)
  rw [loopCodec,writer,reader]
  rfl

theorem chosen_message (ctx : Base U B base) (radix : number B base=h+1)
    (fit : m≤n) (size : h+1<256^m) (cap : (h+1)*(h+1)<256^n)
    (data : Bytes) (len : data.length=n)
    (chosen : decode data<decode (drawBound m n (h+1))) :
    ∃ msg : Msg h, writeMessage m n msg=data ∧
      popBytes U B base data = (placed m n msg.1.val,limbs B base.length msg.2.val) := by
  rw [(square_bound fit size (Nat.succ_pos h) cap).2] at chosen
  let x : Digit h := ⟨decode data/(h+1),(Nat.div_lt_iff_lt_mul (Nat.succ_pos h)).2 chosen⟩
  let y : Digit h := ⟨decode data%(h+1),Nat.mod_lt _ (Nat.succ_pos h)⟩
  have eq : writeMessage m n (x,y)=data := by
    rw [message_bytes _ fit size (Nat.le_of_lt cap)]
    change encode n ((h+1)*(decode data/(h+1))+decode data%(h+1))=data
    rw [Nat.div_add_mod,←len,encode_decode]
  refine ⟨(x,y),eq,?_⟩
  have inv := popped_message (x,y) ctx radix fit size (Nat.le_of_lt cap)
  rw [eq] at inv
  exact inv

theorem dimension_codec {msg salt cap : Nat} (w : Width U B cap)
    (dims : Dimensions (h+1) m msg n salt) (valid : Digit h → Bool) :
    loopCodec U B (limbs B cap (h+1)) h (2^salt) m n valid =
    codec h (2^salt) n valid := by
  have arithmetic := concrete_base w dims
  obtain ⟨_,size,_,_,_,_,fit,_,_,_,capacity⟩ := dims
  exact codec_eq arithmetic.1 arithmetic.2 fit size (by rw [limit_formula]; exact capacity) valid

variable {Γ K : Type} (X : Action h Γ) (valid : Digit h → Bool)
  (complete : ∀ a, valid (public X a)=true)
  (ctx : Base U B base) (radix : number B base=h+1)
  (fit : m≤n) (size : h+1<256^m) (capacity : limit h s≤256^n)
  (G : Msg h → Γ × Fin s) (H : Msg h → K) (a : Γ)

include complete ctx radix fit size capacity in
theorem indexed_agreement (msg : Msg h) :
    let c := loopCodec U B base h s m n valid
    decaps X c G H a (encrypt X c G (public X a) msg)=some (H msg) := by
  rw [codec_eq ctx radix fit size capacity valid]
  exact honest_bytes X valid complete capacity G H a msg

include complete ctx radix fit size capacity in
theorem indexed_acceptance (data : Bytes) (key : K) :
    let c := loopCodec U B base h s m n valid
    decaps X c G H a data=some key ↔
      ∃ msg, encrypt X c G (public X a) msg=data ∧ H msg=key := by
  rw [codec_eq ctx radix fit size capacity valid]
  exact accepted_bytes X valid complete capacity G H a data key

#print axioms chosen_message
#print axioms dimension_codec
#print axioms indexed_agreement
#print axioms indexed_acceptance
#print axioms square_bound
#print axioms message_bytes
#print axioms popped_message
#print axioms packet_bytes
#print axioms reads_one
#print axioms reads_packet
#print axioms parser_eq
#print axioms codec_eq
#print axioms placed
#print axioms drawBound
#print axioms writeMessage
#print axioms writePacket
#print axioms readOne
#print axioms readPacket
#print axioms parsePacket
#print axioms loopCodec
end Chord.C90.Radix
