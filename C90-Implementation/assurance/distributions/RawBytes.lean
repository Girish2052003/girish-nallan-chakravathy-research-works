import Parameters
import Pop

/-! Uniform fixed-length raw byte arrays, high-byte masks and the exact
    bounded sampling laws transported to those arrays. -/
namespace Chord.RawBytes
open Chord.Counting Chord.Tapes Chord.DistributionProfile ChordWire
open scoped Classical
noncomputable section

abbrev Block (n : ℕ) := List.Vector Byte n

def readBlock (n : ℕ) : Block n ≃ Fin (256^n) where
  toFun := fun v => ⟨decode v.val,by simpa only [v.property] using decode_bound v.val⟩
  invFun := fun x => ⟨encode n x.val,length_encode _ _⟩
  left_inv := by
    intro v
    apply Subtype.ext
    change encode n (decode v.val) = v.val
    simpa only [v.property] using encode_decode v.val
  right_inv := fun x => Fin.ext (decode_encode _ _ x.isLt)

def raw {n m : ℕ} (width : m = 256^n) : Block n ≃ Fin m :=
  (readBlock n).trans (finCongr width.symm)

theorem raw_value {n m : ℕ} (width : m = 256^n) (v : Block n) :
    (raw width v).val = decode v.val := rfl

def mappedBatch {A B : Type} (e : A ≃ B) (count : ℕ) :
    List.Vector A count ≃ List.Vector B count where
  toFun := List.Vector.map e
  invFun := List.Vector.map e.symm
  left_inv := by
    intro xs
    apply List.Vector.ext
    intro i
    rw [List.Vector.get_map,List.Vector.get_map,Equiv.symm_apply_apply]
  right_inv := by
    intro xs
    apply List.Vector.ext
    intro i
    rw [List.Vector.get_map,List.Vector.get_map,Equiv.apply_symm_apply]

def maskHead (mask : ℕ) : Bytes → Bytes
  | [] => []
  | a::xs => ByteOps.low (a.val &&& mask) :: xs

theorem mask_value (a : Byte) (xs : Bytes) (k : ℕ) :
    decode (maskHead (2^k-1) (a::xs)) = decode (a::xs) % (2^k*256^xs.length) := by
  have sm : a.val % 2^k < 256 := Nat.lt_of_le_of_lt (Nat.mod_le _ _) a.isLt
  have m : (ByteOps.low (a.val &&& (2^k-1))).val = a.val % 2^k := by
    change (a.val &&& (2^k-1)) % 256 = _
    rw [Nat.and_two_pow_sub_one_eq_mod,Nat.mod_eq_of_lt sm]
  have e := Nat.div_add_mod (decode (a::xs) % (2^k*256^xs.length)) (256^xs.length)
  rw [Nat.mod_mul_left_div_self,Nat.mod_mul_left_mod] at e
  have pos : 0 < 256^xs.length := Nat.pow_pos (by decide)
  rw [ByteOps.decode_cons,Nat.mul_add_div pos,Nat.div_eq_of_lt (decode_bound xs),Nat.add_zero,
    Nat.mul_add_mod,Nat.mod_eq_of_lt (decode_bound xs)] at e
  rw [maskHead,ByteOps.decode_cons,m,ByteOps.decode_cons]
  exact e

theorem mask_block {n : ℕ} (positive : 0 < n) (v : Block n) (k : ℕ) :
    decode (maskHead (2^k-1) v.val) = decode v.val % (2^k*256^(n-1)) := by
  obtain ⟨xs,len⟩ := v
  cases xs with
  | nil => simp at len; omega
  | cons a xs =>
    have e : n-1 = xs.length := by simp at len; omega
    rw [e]
    exact mask_value a xs k

structure Masked (d : Params) : Prop where
  mw : 0 < d.mw
  sw : 0 < d.sw
  stream : 32 ≤ d.gw
  label : d.t < 65536
  messageMask : d.mask = 2^(8-d.mDiscard)-1
  messageSymbols : d.L = 2^(8-d.mDiscard)*256^(d.mw-1)
  keySymbols : 16^d.n = 2^(8-d.keyDiscard)*256^(d.sw-1)
  keyMask : (if d.n%2 = 1 then 15 else 255) = 2^(8-d.keyDiscard)-1

theorem masked128 : Masked p128 := by constructor <;> decide +kernel
theorem masked192 : Masked p192 := by constructor <;> decide +kernel
theorem masked256 : Masked p256 := by constructor <;> decide +kernel

variable (d : Params) (v : Valid d)

theorem message_mask (m : Masked d) (x : Block d.mw) :
    decode (maskHead d.mask x.val) = (raw v.mWidth x).val % d.L := by
  rw [m.messageMask,mask_block m.mw,raw_value,m.messageSymbols]

theorem key_mask (m : Masked d) (x : Block d.sw) :
    decode (maskHead (if d.n%2 = 1 then 15 else 255) x.val) =
      (raw v.keyWidth x).val % 16^d.n := by
  rw [m.keyMask,mask_block m.sw,raw_value,m.keySymbols]

def sampleMessage (v : Valid d) (xs : List.Vector (Block d.mw) 256) :=
  drawMessage d (xs.map (raw v.mWidth))

theorem message_mass (output : Option (Msg d.h)) :
    mass (sampleMessage d v) output = mass (drawMessage d) output :=
  mass_reindex (drawMessage d) (mappedBatch (raw v.mWidth) 256) output

variable {Γ : Type} [AddCommGroup Γ] (X : Action d.h Γ) (act : Tape d.n → Γ)

def sampleKey (v : Valid d) (xs : List.Vector (Block d.sw) 2) :=
  drawKey d X act (xs.map (raw v.keyWidth))

theorem key_mass (output : Option (Tape d.n)) :
    mass (sampleKey d X act v) output = mass (drawKey d X act) output :=
  mass_reindex (drawKey d X act) (mappedBatch (raw v.keyWidth) 2) output

#print axioms raw_value
#print axioms mask_value
#print axioms mask_block
#print axioms masked128
#print axioms masked192
#print axioms masked256
#print axioms message_mask
#print axioms key_mask
#print axioms message_mass
#print axioms key_mass
end
end Chord.RawBytes
