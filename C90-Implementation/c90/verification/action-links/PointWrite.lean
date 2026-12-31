import ActionEnd
import Wire

/-! The big-endian byte stores in ch_write and the two-byte profile
    and step encodings in ch_param. -/
namespace Chord.ActionLinks.Framing
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
open ChordWire (Byte)
open Chord.C90.Montgomery
variable {h bits m i v : ℕ} {c : FieldCtx h} {xs : Digits} {a : R h}

def octet (m : ℕ) (xs : Digits) (i : ℕ) : Byte :=
  if i < xs.length*m then
    ⟨((xs[i/m]?.getD 0) >>> (i%m*8))%256,Nat.mod_lt _ (by decide)⟩
  else 0

def emit (m : ℕ) (xs : Digits) : ℕ → ℕ → ChordWire.Bytes
  | 0, _ => []
  | n+1, i => emit m xs n (i+1) ++ [octet m xs i]

theorem octet_exact (pos : 0 < m) (ok : good (256^m) xs)
    (room : i < xs.length*m) : (octet m xs i).val = number (256^m) xs / 256^i % 256 := by
  rw [octet,if_pos room]
  simp only [Nat.shiftRight_eq_div_pow,← Bytes.grouped]
  have atWord : xs[i/m]?.getD 0 = number (256^m) xs / (256^m)^(i/m) % 256^m := by
    rw [Bytes.grouped] at ok ⊢
    exact Abscissa.Words.word_read ok _
  have rem := Nat.mod_lt i pos
  have split : 256^m = 256^(i%m)*256^(m-i%m) := by
    rw [← Nat.pow_add,Nat.add_sub_of_le rem.le]
  have low : 256 ∣ 256^(m-i%m) := by
    rw [show m-i%m=(m-i%m-1)+1 by omega,Nat.pow_succ]
    exact Nat.dvd_mul_left _ _
  have trim (v : ℕ) : v % 256^m / 256^(i%m) % 256 = v / 256^(i%m) % 256 := by
    rw [split,Nat.mod_mul_right_div_self,Nat.mod_mod_of_dvd _ low]
  rw [atWord,trim,Nat.div_div_eq_div_mul,← Nat.pow_mul,← Nat.pow_add,Nat.div_add_mod]

theorem emit_exact (pos : 0 < m) (ok : good (256^m) xs) (n i : ℕ)
    (space : n+i ≤ xs.length*m) :
    emit m xs n i = ChordWire.encode n (number (256^m) xs / 256^i) := by
  induction n generalizing i with
  | zero => rfl
  | succ n ih =>
    rw [emit,ChordWire.encode,ih _ (by omega),Nat.div_div_eq_div_mul,← Nat.pow_succ]
    congr 2
    exact Fin.ext (octet_exact pos ok (by omega))

theorem write_exact (w : Words c xs v) (shape : Shape c bits) :
    emit (width c/8) xs ((bits+7)/8) 0 = ChordWire.encode ((bits+7)/8) v := by
  have eq := (byte_width c).2.2
  have ok := w.limbs
  rw [eq] at ok
  have size := (digest_space shape).2
  rw [emit_exact (byte_width c).1 ok _ _ (by rw [w.size]; exact size),
    pow_zero,Nat.div_one,← eq,w.val]

def normal (c : FieldCtx h) (xs : Digits) :=
  padded c.cap (mul c xs ((scalar c 1).take c.n))

theorem normal_exact (ra : Represents c xs a) : Words c (normal c xs) a.val := by
  have unit := scalar_exact (c:=c) (lt_trans (by decide : 1<4) c.width.word)
  have size : c.n ≤ (scalar c 1).length := by rw [unit.size]; exact c.spec.layout.2.2.2.1
  have small : 1 < 2*h+1 := c.spec.prime.1
  have work := active_prefix c.spec.layout.2.1 unit.limbs size
    (by rw [unit.val]; have := c.spec.layout.2.2.2.2.2.1; omega)
  have val := work.2.2.1.trans unit.val
  have out := leave_exact ra ⟨work.1,work.2.1,by rw [val]; exact small⟩ val
  exact words_pad out.1.limbs out.1.size out.2

def narrow (x : ℕ) : Byte := ⟨x%256,Nat.mod_lt _ (by decide)⟩

def halfword (x : ℕ) : ChordWire.Bytes := [narrow (x >>> 8),narrow x]

theorem halfword_exact (x : ℕ) : halfword x = ChordWire.encode 2 x := by
  have shift : x >>> 8 = x / 256 := Nat.shiftRight_eq_div_pow x 8
  exact congrArg (fun y => [narrow y,narrow x]) shift

#print axioms octet_exact
#print axioms emit_exact
#print axioms write_exact
#print axioms normal_exact
#print axioms halfword_exact
end Chord.ActionLinks.Framing
