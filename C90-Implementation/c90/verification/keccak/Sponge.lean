import Keccak
import Transcript

namespace Chord.C90.Keccak
open Chord.C90.Lanes

abbrev Octet := BitVec 8
abbrev BytePos := Fin 136

def splitByte (v : Octet) (i : BytePos) : Pair :=
  let part := v.setWidth 32 <<< (8*(i.val%4))
  if i.val%8 ≥ 4 then (part,0) else (0,part)

theorem low (v : Octet) (s : Nat) (hs : s ≤ 24) :
    join 0 (v.setWidth 32 <<< s) = v.setWidth 64 <<< s := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [join,BitVec.getLsbD_append,BitVec.getLsbD_shiftLeft,
    BitVec.getLsbD_setWidth,BitVec.getLsbD_zero]
  split
  · simp [hi,show i < 32 by omega,show i - s < 32 by omega,show i - s < 64 by omega]
  · rw [BitVec.getLsbD_ge v _ (by omega : 8 ≤ i-s)]
    simp

theorem high (v : Octet) (s : Nat) (hs : s ≤ 24) :
    join (v.setWidth 32 <<< s) 0 = v.setWidth 64 <<< (32+s) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [join,BitVec.getLsbD_append,BitVec.getLsbD_shiftLeft,
    BitVec.getLsbD_setWidth,BitVec.getLsbD_zero]
  split
  · simp [show ¬32+s ≤ i by omega]
  · simp [hi,show i-32 < 32 by omega, show i-32 < s ↔ i < 32+s by omega,show i-32-s < 32 by omega,show i-(32+s) < 64 by omega,
      show i-32-s = i-(32+s) by omega, show s ≤ i-32 ↔ 32+s ≤ i by omega,
      show i-(32+s) < 32 by omega]

theorem pack_byte (v : Octet) (i : BytePos) :
    pack (splitByte v i) = v.setWidth 64 <<< (8*(i.val%8)) := by
  obtain ⟨_,hs,hoff⟩ := rate_address i.val i.isLt
  simp only [splitByte,pack,hoff]
  split
  · exact high v _ hs
  · rw [Nat.zero_add]; exact low v _ hs

def subByte (p : Pair) (i : BytePos) : Octet :=
  let h := if i.val%8 ≥ 4 then p.1 else p.2
  (h >>> (8*(i.val%4))).setWidth 8

theorem byte_read (p : Pair) (i : BytePos) :
    subByte p i = ((pack p) >>> (8*(i.val%8))).setWidth 8 := by
  obtain ⟨_,hs,hoff⟩ := rate_address i.val i.isLt
  apply BitVec.eq_of_getLsbD_eq
  intro j hj
  simp only [subByte,pack,join,BitVec.getLsbD_setWidth,BitVec.getLsbD_ushiftRight,
    BitVec.getLsbD_append,hoff,decide_eq_true hj,Bool.true_and]
  split
  · simp [show ¬32 + 8*(i.val%4) + j < 32 by omega,
      show 32 + 8*(i.val%4) + j - 32 = 8*(i.val%4) + j by omega]
  · simp [show 8*(i.val%4) + j < 32 by omega]

def atX (i : BytePos) : I := ⟨i.val/8%5,Nat.mod_lt _ (by decide)⟩
def atY (i : BytePos) : I := ⟨i.val/8/5,by have := i.isLt; omega⟩

theorem rate_index (i : BytePos) :
    (atX i).val + 5*(atY i).val = i.val/8 ∧ i.val/8 < 17 := by
  have := i.isLt
  simp only [atX,atY]
  omega

def addC (a : State Pair) (i : BytePos) (v : Octet) : State Pair :=
  fun x y => if (x,y) = (atX i,atY i) then sx (a x y) (splitByte v i) else a x y

def add64 (a : State Wide) (i : BytePos) (v : Octet) : State Wide :=
  fun x y => if (x,y) = (atX i,atY i) then
    a x y ^^^ (v.setWidth 64 <<< (8*(i.val%8))) else a x y

theorem absorb_byte (a : State Pair) (i : BytePos) (v : Octet) :
    liftState (addC a i v) = add64 (liftState a) i v := by
  funext x y
  simp only [liftState,addC,add64]
  split <;> simp only [pack_xor,pack_byte]

#print axioms low
#print axioms high
#print axioms pack_byte
#print axioms byte_read
#print axioms rate_index
#print axioms absorb_byte
end Chord.C90.Keccak

namespace Chord.C90.Keccak
open Chord.Transcript

abbrev Cursor (α : Type) := State α × BytePos

def liftCursor (q : Cursor Pair) : Cursor Wide := (liftState q.1,q.2)

def stepC (q : Cursor Pair) (v : Octet) : Cursor Pair :=
  let a := addC q.1 q.2 v
  if h : q.2.val + 1 < 136 then (a,⟨q.2.val+1,h⟩) else (permuteC a,0)

def step64 (q : Cursor Wide) (v : Octet) : Cursor Wide :=
  let a := add64 q.1 q.2 v
  if h : q.2.val + 1 < 136 then (a,⟨q.2.val+1,h⟩) else (permute64 a,0)

theorem step_matches (q : Cursor Pair) (v : Octet) :
    liftCursor (stepC q v) = step64 (liftCursor q) v := by
  simp only [stepC,step64,liftCursor]
  split <;> simp only [keccak_f,absorb_byte]

theorem feed_matches (q : Cursor Pair) (m : List Octet) :
    liftCursor (m.foldl stepC q) = m.foldl step64 (liftCursor q) := by
  induction m generalizing q with
  | nil => rfl
  | cons v m ih => simp only [List.foldl_cons,ih,step_matches]

theorem cursor_position (q : Cursor Pair) (m : List Octet) :
    (m.foldl stepC q).2.val = (q.2.val + m.length) % 136 := by
  induction m generalizing q with
  | nil => simp [Nat.mod_eq_of_lt q.2.isLt]
  | cons v m ih =>
    rw [List.foldl_cons, ih, List.length_cons]
    have := q.2.isLt
    simp only [stepC]
    split <;> simp only [Fin.val_zero] <;> omega

/-- The suffix and the terminal padding bit can share the last byte. -/
def lastC (q : Cursor Pair) := addC (addC q.1 q.2 0x1f) 135 0x80
def last64 (q : Cursor Wide) := add64 (add64 q.1 q.2 0x1f) 135 0x80

theorem pad_matches (q : Cursor Pair) :
    liftState (lastC q) = last64 (liftCursor q) := by
  simp only [lastC,last64,liftCursor,absorb_byte]

/-- None is the C sentinel i=RATE. It defers the next permutation until
    there is an actual output request. -/
abbrev Pending := State Pair × Option BytePos
def ready (z : Pending) : Cursor Pair :=
  match z.2 with
  | none => (permuteC z.1,0)
  | some i => (z.1,i)

def nextC (q : Cursor Pair) : Pending :=
  (q.1,if h : q.2.val + 1 < 136 then some ⟨q.2.val+1,h⟩ else none)
def next64 (q : Cursor Wide) : Cursor Wide :=
  if h : q.2.val + 1 < 136 then (q.1,⟨q.2.val+1,h⟩) else (permute64 q.1,0)

theorem next_matches (q : Cursor Pair) :
    liftCursor (ready (nextC q)) = next64 (liftCursor q) := by
  by_cases h : q.2.val + 1 < 136 <;> simp [liftCursor,ready,nextC,next64,keccak_f,h]

def squeezeC : Nat → Pending → List Octet
  | 0, _ => []
  | n+1, z =>
    let q := ready z
    subByte (q.1 (atX q.2) (atY q.2)) q.2 :: squeezeC n (nextC q)

def squeeze64 : Nat → Cursor Wide → List Octet
  | 0, _ => []
  | n+1, q =>
    let b := ((q.1 (atX q.2) (atY q.2)) >>> (8*(q.2.val%8))).setWidth 8
    b :: squeeze64 n (next64 q)

theorem squeeze_matches (n : Nat) (z : Pending) :
    squeezeC n z = squeeze64 n (liftCursor (ready z)) := by
  induction n generalizing z with
  | zero => rfl
  | succ n ih =>
    simp only [squeezeC,squeeze64,ih,next_matches,byte_read]
    rfl

def zeroC : Cursor Pair := (fun _ _ => (0,0),0)
def zero64 : Cursor Wide := (fun _ _ => 0,0)

def shakeC (m : List Octet) (n : Nat) :=
  squeezeC n (lastC (m.foldl stepC zeroC),none)
def shake64 (m : List Octet) (n : Nat) :=
  squeeze64 n (permute64 (last64 (m.foldl step64 zero64)),0)

theorem all_messages (m : List Octet) (n : Nat) : shakeC m n = shake64 m n := by
  rw [shakeC,shake64,squeeze_matches]
  have z : liftCursor zeroC = zero64 := by
    apply Prod.ext
    · funext x y
      exact (show pack (0,0) = 0 by decide +kernel)
    · rfl
  change squeeze64 n (liftState (permuteC (lastC (m.foldl stepC zeroC))), 0) = _
  rw [keccak_f,pad_matches,feed_matches,z]

theorem shake_length (m : List Octet) (n : Nat) : (shakeC m n).length = n := by
  have aux : ∀ k z, (squeezeC k z).length = k := by
    intro k
    induction k with
    | zero => intro z; rfl
    | succ k ih => intro z; simp [squeezeC,ih]
  exact aux _ _

def input (bs : ChordWire.Bytes) := bs.map (fun b => BitVec.ofNat 8 b.val)

theorem framed (profile : Fin 65536) (tag : ChordWire.Byte) (pw mw pk m n : Nat) :
    let bs := input (frame profile tag pw mw pk m)
    bs.length = 25 + pw + mw ∧ shakeC bs n = shake64 bs n ∧ (shakeC bs n).length = n := by
  dsimp only
  exact ⟨by simp [input,frame_size],all_messages _ _,shake_length _ _⟩

#print axioms step_matches
#print axioms feed_matches
#print axioms cursor_position
#print axioms pad_matches
#print axioms next_matches
#print axioms squeeze_matches
#print axioms all_messages
#print axioms shake_length
#print axioms framed
end Chord.C90.Keccak
