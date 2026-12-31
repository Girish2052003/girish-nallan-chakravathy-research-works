import CallModel

/-! Indexed salt prefix check of unpack() and right-aligned salt
    extraction in encrypt(). Salt is the low s bits of a byte array. -/
namespace Chord.C90.Radix
open ChordWire Chord.Concrete Chord.ByteOps Chord.Certificates

def collect (data : Bytes) : Nat → Nat
 | 0 => 0
 | k+1 => collect data k ||| (readAt data k).val

def badSalt (s : Nat) (data : Bytes) : Nat :=
  let start := data.length-(s+7)/8
  let bad := collect data start
  if s%8=0 then bad else bad ||| ((readAt data start).val >>> (s%8))

theorem or_zero (x y : Nat) : x ||| y = 0 ↔ x=0 ∧ y=0 := by
  have left (a b : Nat) (e : a ||| b = 0) : a=0 := by
    calc
      a = a ||| 0 := (Nat.or_zero a).symm
      _ = a ||| (a ||| b) := by rw [e]
      _ = 0 := by rw [← Nat.or_assoc,Nat.or_self,e]
  exact ⟨fun e => ⟨left x y e,left y x ((Nat.or_comm y x).trans e)⟩,
    by rintro ⟨rfl,rfl⟩; rfl⟩

theorem collect_zero (data : Bytes) (k : Nat) :
    collect data k = 0 ↔ ∀ i, i<k → (readAt data i).val = 0 := by
  induction k with
  | zero => simp [collect]
  | succ k ih =>
    rw [collect,or_zero,ih]
    constructor
    · rintro ⟨pre,last⟩ i lt
      by_cases endAt : i=k
      · rw [endAt,last]
      · exact pre i (by omega)
    · intro step
      exact ⟨fun i hi => step i (by omega), step k (by omega)⟩

theorem collect_prefix (pre tail : Bytes) :
    collect (pre++tail) pre.length=0 ↔ ∀ a ∈ pre, a.val=0 := by
  rw [collect_zero]
  constructor
  · intro test a ha
    obtain ⟨i,hi,rfl⟩ := List.mem_iff_getElem.mp ha
    simpa only [readAt,List.getElem?_append_left hi,List.getElem?_eq_getElem hi,
      Option.getD_some] using test i hi
  · intro test i hi
    simp only [readAt,List.getElem?_append_left hi,List.getElem?_eq_getElem hi,Option.getD_some]
    exact test _ (List.getElem_mem hi)

theorem collect_byte (data : Bytes) (k : Nat) : collect data k < 2^8 := by
  induction k with
  | zero => rw [collect]; decide
  | succ k ih =>
    rw [collect]
    exact Nat.or_lt_two_pow ih (readAt data k).isLt

theorem bad_byte (s : Nat) (data : Bytes) : badSalt s data < 2^8 := by
  unfold badSalt
  dsimp only
  split
  · exact collect_byte _ _
  · exact Nat.or_lt_two_pow (collect_byte _ _)
      (Nat.lt_of_le_of_lt (Nat.shiftRight_le _ _) (readAt data _).isLt)

def kept (s : Nat) := if s%8=0 then 8 else s%8

theorem salt_bits {s : Nat} (pos : 0<s) :
    0<kept s ∧ kept s≤8 ∧ 0<(s+7)/8 ∧
    s=kept s + 8*((s+7)/8-1) ∧ 8*((s+7)/8)-s=8-kept s := by
  unfold kept
  split <;> omega

theorem prefix_check (pre : Bytes) (d : Byte) (ds : Bytes) (s : Nat)
    (len : (s+7)/8=ds.length+1) (pos : 0<s) :
    badSalt s (pre++d::ds)=0 ↔ decode (pre++d::ds)<2^s := by
  have work := salt_bits pos
  have eq := work.2.2.2.1
  rw [len,Nat.add_sub_cancel] at eq
  have spec := salt_check pre d ds (kept s) work.2.1
  rw [←eq] at spec
  rw [spec,badSalt]
  simp only [List.length_append,List.length_cons,len,Nat.add_sub_cancel,read_here]
  by_cases aligned : s%8=0
  · have fit : d.val/2^8=0 := Nat.div_eq_of_lt d.isLt
    simp only [aligned,if_true,kept,fit,and_true,collect_prefix]
  · simp only [aligned,if_false,kept,or_zero,collect_prefix,Nat.shiftRight_eq_div_pow]

theorem bad_exact {s : Nat} (data : Bytes) (pos : 0<s) (room : (s+7)/8≤data.length) :
    badSalt s data=0 ↔ decode data<2^s := by
  let start := data.length - (s+7)/8
  have inside : start<data.length := by have := (salt_bits pos).2.2.1; omega
  have pieces := List.take_append_drop start data
  rw [List.drop_eq_getElem_cons inside] at pieces
  have len : (s+7)/8=(data.drop (start+1)).length+1 := by rw [List.length_drop]; omega
  have spec := prefix_check (data.take start) data[start] (data.drop (start+1)) s len pos
  rwa [pieces] at spec

def masked (s : Nat) (d : Byte) : Byte :=
  ⟨d.val &&& (255 >>> (8*((s+7)/8)-s)), Nat.lt_of_le_of_lt Nat.and_le_left d.isLt⟩

def saltInput (s n : Nat) (raw : Bytes) :=
  let bytes := (s+7)/8
  let start := raw.length-bytes
  List.replicate (n-bytes) (0 : Byte) ++
    masked s (readAt raw start) :: raw.drop (start+1)

theorem mask_eq {s : Nat} (d : Byte) (pos : 0<s) :
    (masked s d).val=d.val%2^kept s := by
  have work := salt_bits pos
  have shape : ∀ i : Fin 9, 255 >>> (8-i.val)=2^i.val-1 := by decide +kernel
  have keep : kept s<9 := Nat.lt_succ_of_le work.2.1
  have eq := shape ⟨kept s,keep⟩
  dsimp only [masked]
  rw [work.2.2.2.2,eq,Nat.and_two_pow_sub_one_eq_mod]

theorem low_salt {s : Nat} (pre : Bytes) (d : Byte) (ds : Bytes)
    (len : (s+7)/8=ds.length+1) (pos : 0<s) :
    decode (masked s d :: ds)=decode (pre++d::ds)%2^s := by
  have work := salt_bits pos
  have exp := work.2.2.2.1
  rw [len,Nat.add_sub_cancel] at exp
  have hi : s≤8*(ds.length+1) := by have := work.2.1; omega
  have dvd := Nat.pow_dvd_pow 2 hi
  rw [Nat.pow_mul,show 2^8=256 by decide] at dvd
  have eq := Nat.mod_mod_of_dvd (decode (pre++d::ds)) dvd
  have fit : decode (d::ds)<256^(ds.length+1) := decode_bound (d::ds)
  rw [decode_concat,List.length_cons,Nat.mul_add_mod,Nat.mod_eq_of_lt fit] at eq
  have pow : 2^s=2^(kept s)*256^ds.length := by
    conv => lhs; rw [exp,Nat.pow_add,Nat.pow_mul]
  have div := Nat.div_add_mod (decode (d::ds)%(2^(kept s)*256^ds.length)) (256^ds.length)
  rw [Nat.mod_mul_left_div_self,Nat.mod_mul_left_mod,decode_cons,
      Nat.mul_add_div (show 0<256^ds.length from Nat.pow_pos (by decide)),
      Nat.div_eq_of_lt (decode_bound ds),Nat.add_zero,Nat.mul_add_mod,
      Nat.mod_eq_of_lt (decode_bound ds)] at div
  rw [decode_concat,List.length_cons,←eq,pow,decode_cons,decode_cons,mask_eq _ pos]
  exact div

theorem salt_written {s n : Nat} (raw : Bytes) (pos : 0<s)
    (enough : (s+7)/8≤raw.length) (room : (s+7)/8≤n) :
    saltInput s n raw=encode n (decode raw % 2^s) := by
  let start := raw.length-(s+7)/8
  have inside : start<raw.length := by have := (salt_bits pos).2.2.1; omega
  have pieces := List.take_append_drop start raw
  rw [List.drop_eq_getElem_cons inside] at pieces
  have len : (s+7)/8=(raw.drop (start+1)).length+1 := by rw [List.length_drop]; omega
  have eq := low_salt (raw.take start) raw[start] (raw.drop (start+1)) len pos
  rw [pieces] at eq
  have actual : readAt raw start=raw[start] := by
    simp only [readAt,List.getElem?_eq_getElem inside,Option.getD_some]
  have extent : (saltInput s n raw).length=n := by
    simp only [saltInput,List.length_append,List.length_replicate,List.length_cons,List.length_drop]
    omega
  have val : decode (saltInput s n raw)=decode raw%2^s := by
    rw [saltInput]
    rw [decode_concat,zeros,Nat.mul_zero,Nat.zero_add,←eq]
    change decode (masked s (readAt raw start) :: raw.drop (start+1))=_
    rw [actual]
  have inv := encode_decode (saltInput s n raw)
  rw [extent,val] at inv
  exact inv.symm

def SaltSize (s count n : Nat) :=
  0<s ∧ (s+7)/8≤n ∧ (s+7)/8≤(4*count+s+7)/8 ∧ (4*count+s+7)/8≤178 ∧ n≤498

theorem concrete_salt :
    SaltSize 8 3 4 ∧
    SaltSize (4*128+1-factors128.length) factors128.length 250 ∧
    SaltSize (4*192+1-factors192.length) factors192.length 374 ∧
    SaltSize (4*256+1-factors256.length) factors256.length 498 := by
  unfold SaltSize
  decide +kernel

variable {U B h n m s : Nat} {base : List Nat}

def saltDigit (s : Nat) (raw : Bytes) : Fin (2^s) :=
  ⟨decode raw%2^s,Nat.mod_lt _ (Nat.pow_pos (by decide))⟩

def withSalt (s m n : Nat) (raw : Bytes) (v : Digit h) (body : Msg h) :=
  let a := appendBytes m (h+1) (saltInput s n raw) v.val
  let x := appendBytes m (h+1) a body.1.val
  appendBytes m (h+1) x body.2.val

theorem written_packet (raw : Bytes) (v : Digit h) (body : Msg h)
    (pos : 0<s) (enough : (s+7)/8≤raw.length) (room : (s+7)/8≤n)
    (fit : m≤n) (size : h+1<256^m) (capacity : limit h (2^s)≤256^n) :
    withSalt s m n raw v body=encode n (join (h:=h) (saltDigit s raw,v,body)) := by
  have work := (packet_bytes (h:=h) (saltDigit s raw,v,body) fit size).trans
    (packing _ capacity)
  rw [withSalt,salt_written raw pos enough room]
  exact work

def checkedSplit (U B : Nat) (base : List Nat) (h s : Nat) (data : Bytes) :
    Option (Packet h (2^s)) :=
  let y := readOne U B base data
  let x := readOne U B base y.1
  let v := readOne U B base x.1
  if badSalt s v.1=0 then
    some (saltDigit s v.1,lowDigit h v.2,lowDigit h x.2,lowDigit h y.2)
  else none

def checkedParse (U B : Nat) (base : List Nat) (h s n : Nat) (valid : Digit h → Bool)
    (data : Bytes) : Option (Packet h (2^s)) := do
  if data.length ≠ n then none else
    let q ← checkedSplit U B base h s data
    if valid q.2.1 then some q else none

variable (ctx : Base U B base) (radix : Chord.C90.Montgomery.number B base=h+1)

include ctx radix in
theorem digit_bounds (data : Bytes) :
    let out := readOne U B base data
    out.1.length=data.length ∧ out.2<h+1 ∧ (lowDigit h out.2).val=out.2 := by
  rw [reads_one ctx radix,pop_value _ _ (Nat.succ_pos h)]
  exact ⟨length_encode ..,Nat.mod_lt _ (Nat.succ_pos h),Nat.mod_mod ..⟩

include ctx radix in
theorem split_with_check (data : Bytes) (pos : 0<s) (room : (s+7)/8≤data.length) :
    checkedSplit U B base h s data = readPacket U B base h (2^s) data := by
  let y := readOne U B base data
  let x := readOne U B base y.1
  let v := readOne U B base x.1
  have len : v.1.length=data.length := (digit_bounds ctx radix x.1).1.trans
    ((digit_bounds ctx radix y.1).1.trans (digit_bounds ctx radix data).1)
  have spec := bad_exact v.1 pos (by rw [len]; exact room)
  by_cases lt : decode v.1<2^s
  · have ok := spec.mpr lt
    unfold v x y at lt ok
    simp only [checkedSplit,readPacket,ok,if_true,lt,dif_pos,saltDigit,Nat.mod_eq_of_lt]
  · have bad := mt spec.mp lt
    unfold v x y at lt bad
    simp only [checkedSplit,readPacket,bad,if_false,lt,dite_false]

include ctx radix in
theorem salt_parser (valid : Digit h → Bool) (data : Bytes) (pos : 0<s) (room : (s+7)/8≤n) :
    checkedParse U B base h s n valid data=(codec h (2^s) n valid).parse data := by
  rw [←parser_eq ctx radix (2^s) n valid data]
  by_cases len : data.length=n
  · have check := split_with_check ctx radix data pos (by rw [len]; exact room)
    simp only [checkedParse,parsePacket,check]
  · simp only [checkedParse,parsePacket,ne_eq,len,not_false_eq_true,if_true]

#print axioms or_zero
#print axioms collect_zero
#print axioms collect_prefix
#print axioms collect_byte
#print axioms bad_byte
#print axioms salt_bits
#print axioms prefix_check
#print axioms bad_exact
#print axioms mask_eq
#print axioms low_salt
#print axioms salt_written
#print axioms concrete_salt
#print axioms written_packet
#print axioms digit_bounds
#print axioms split_with_check
#print axioms salt_parser
#print axioms collect
#print axioms badSalt
#print axioms kept
#print axioms masked
#print axioms saltInput
#print axioms SaltSize
#print axioms saltDigit
#print axioms withSalt
#print axioms checkedSplit
#print axioms checkedParse
end Chord.C90.Radix
