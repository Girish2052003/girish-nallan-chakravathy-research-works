import Wire
namespace Chord.Transcript
open ChordWire

def domain : Bytes :=
  [83,71,45,68,73,70,82,65,47,82,49,56,47,67,104,111,114,100,47,118,49,0]

def frame (profile : Fin 65536) (tag : Byte) (pw mw pk m : Nat) : Bytes :=
  (((domain ++ encode 2 profile.val) ++ [tag]) ++ encode pw pk) ++ encode mw m

theorem frame_size (profile : Fin 65536) (tag : Byte) (pw mw pk m : Nat) :
    (frame profile tag pw mw pk m).length = 25 + pw + mw := by
  simp only [frame, List.length_append, length_encode, List.length_cons, List.length_nil]
  rfl

theorem names (p q : Fin 65536) (g h : Byte) (pw mw pk m uk n : Nat)
    (pb : pk < 256^pw) (ub : uk < 256^pw) (mb : m < 256^mw) (nb : n < 256^mw) :
    frame p g pw mw pk m = frame q h pw mw uk n ↔ p = q ∧ g = h ∧ pk = uk ∧ m = n := by
  constructor
  · intro eq
    unfold frame at eq
    have a := List.append_inj_left eq (by simp [length_encode])
    have b := List.append_inj_left a (by simp [length_encode])
    have c := List.append_inj_left b (by simp [length_encode])
    have d := List.append_inj_right c rfl
    have e := List.append_inj_right b (by simp [length_encode])
    have f := List.append_inj_right a (by simp [length_encode])
    have r := List.append_inj_right eq (by simp [length_encode])
    have pg := congrArg decode d
    have kg := congrArg decode f
    have mg := congrArg decode r
    rw [decode_encode _ _ p.isLt,decode_encode _ _ q.isLt] at pg
    rw [decode_encode _ _ pb,decode_encode _ _ ub] at kg
    rw [decode_encode _ _ mb,decode_encode _ _ nb] at mg
    exact ⟨Fin.ext pg, (List.cons.inj e).1,kg,mg⟩
  · rintro ⟨rfl,rfl,rfl,rfl⟩
    rfl

theorem separated (p q : Fin 65536) (pw mw pk m uk n : Nat) :
    frame p 71 pw mw pk m ≠ frame q 72 pw mw uk n := by
  intro eq
  unfold frame at eq
  have a := List.append_inj_left eq (by simp [length_encode])
  have b := List.append_inj_left a (by simp [length_encode])
  have e := List.append_inj_right b (by simp [length_encode])
  exact (by decide : (71 : Byte) ≠ 72) (List.cons.inj e).1

def tape (digits salt raw : Nat) := (raw / 2^salt) % 16^digits

theorem coin_partition (digits salt raw : Nat) :
    2^salt * tape digits salt raw + raw % 2^salt = raw % (16^digits*2^salt) := by
  have e := Nat.div_add_mod (raw % (16^digits*2^salt)) (2^salt)
  rw [Nat.mod_mul_left_mod,Nat.mod_mul_left_div_self] at e
  exact e

def exponent (raw pos : Nat) : Int := ((↑((raw / 16^pos) % 16)) : Int) - 8

theorem signed_range (raw pos : Nat) : -8 ≤ exponent raw pos ∧ exponent raw pos ≤ 7 := by
  unfold exponent
  omega

theorem kept_bits (digits salt : Nat) : 16^digits * 2^salt = 2^(4*digits+salt) := by
  rw [Nat.pow_add,Nat.pow_mul]

#print axioms frame_size
#print axioms names
#print axioms separated
#print axioms coin_partition
#print axioms signed_range
#print axioms kept_bits
end Chord.Transcript
