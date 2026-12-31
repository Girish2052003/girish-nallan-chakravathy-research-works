import PointBytes
import ArrayDeployment

/-! For every possible digest of the specified length, the masking,
    fallback to two and entry into Montgomery representation produce
    the raw scalar prescribed by the projective batch model. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords Chord.C90.Montgomery
variable {h bits a : ℕ} {c : FieldCtx h} {qs xs : Digits}

structure Digest (bits : ℕ) where
  bytes : Digits
  len : bytes.length = (bits+7)/8
  ok : good 256 bytes

def Digest.raw (x : Digest bits) := Bytes.packed x.bytes

theorem byte_width (c : FieldCtx h) :
    0 < width c/8 ∧ width c/8*8 = width c ∧ c.B=256^(width c/8) := by
  have hw := (width_exact c).2
  have w : width c = 16 ∨ width c = 32 := by unfold width; split <;> simp
  rw [hw,Bytes.grouped]
  rcases w with e|e <;> rw [e] <;> decide

theorem digest_space (shape : Shape c bits) :
    0 < bits ∧ (bits+7)/8 ≤ c.cap*(width c/8) := by
  obtain ⟨j,e,_⟩ := shape.1
  have positive : 0 < bits := by omega
  have le : bits+2 ≤ c.cap*width c :=
    le_trans shape.2.2.1 (Nat.mul_le_mul_right _ c.spec.layout.2.2.2.1)
  have size : bits+2 ≤ c.cap*(width c/8)*8 := by
    rw [Nat.mul_assoc,(byte_width c).2.1]
    exact le
  exact ⟨positive,by omega⟩

def input (c : FieldCtx h) (bits : ℕ) (bs : Digits) :=
  Bytes.read (width c/8) c.cap (Bytes.masked bits bs)

theorem input_exact (shape : Shape c bits) (x : Digest bits) :
    Words c (input c bits x.bytes) (x.raw%2^(bits-1)) := by
  have room := digest_space shape
  have mask := Bytes.mask_shape x.len room.1 x.ok
  have len := mask.1.trans x.len
  have work := Bytes.read_exact (byte_width c).1 (le_trans len.le room.2) mask.2.1
  rw [← (byte_width c).2.2] at work
  exact ⟨work.1,work.2.1,work.2.2.trans mask.2.2⟩

def fallback (c : FieldCtx h) (xs : Digits) :=
  let t := scalar c 2
  List.zipWith (selectWord c.U (decide (lt c xs t=1))) xs t

theorem fallback_exact (u : ULong c) (w : Words c xs a) :
    Words c (fallback c xs) (max 2 a) := by
  have t := scalar_exact (c:=c) (lt_trans (by decide : 2<4) c.width.word)
  obtain ⟨i,pos,e⟩ : ∃ i : ℕ, 0 < i ∧ c.U=2^i := by
    rcases u with h|h
    · exact ⟨32,by decide,h⟩
    · exact ⟨64,by decide,h⟩
  have bound : c.B ≤ 2^i := by rw [← e]; have := c.width.twice; omega
  simp only [fallback,words_lt w t,e,select_scan pos bound w.limbs t.limbs
    (w.size.trans t.size.symm)]
  by_cases small : a<2
  · rw [if_pos small,max_eq_left small.le]
    exact t
  · rw [if_neg small,max_eq_right (not_lt.mp small)]
    exact w

def montgomery (c : FieldCtx h) (xs : Digits) :=
  mul c (xs.take c.n) (initRound c (initialized c).unit (c.n * width c))

theorem montgomery_exact (w : Words c xs a) (lt : a<2*h+1) :
    Represents c (montgomery c xs) (a : R h) := by
  have space : number c.B xs < c.B^c.n := by
    rw [w.val]
    have := c.spec.layout.2.2.2.2.2.1
    omega
  have fit : c.n ≤ xs.length := by rw [w.size]; exact c.spec.layout.2.2.2.1
  have take := active_prefix c.spec.layout.2.1 w.limbs fit space
  have val := take.2.2.1.trans w.val
  have good : Chord.C90.ZWords.Fits c (xs.take c.n) :=
    ⟨take.1,take.2.1,by rw [val]; exact lt⟩
  have rr := (init_constants c).2.2
  exact enter_exact good (by rw [val,ZMod.val_cast_of_lt lt]) rr.1 rr.2

def parameter (c : FieldCtx h) (qs bs : Digits) :=
  montgomery c (fallback c (input c (count c qs) bs))

theorem param_exact (u : ULong c) (fac : Factors c qs) (shape : Shape c bits)
    (profile : Carriers.Profile (2*h+1) bits) (x : Digest bits) :
    Represents c (parameter c qs x.bytes) (Carriers.param (2*h+1) bits x.raw) := by
  rw [parameter,(initialized_layout fac shape).1]
  have w := fallback_exact u (input_exact shape x)
  have upper := Nat.mod_lt x.raw (show 0<2^(bits-1) by positivity)
  have low := profile.lower
  have large := profile.large
  exact montgomery_exact w (by omega)

#print axioms byte_width
#print axioms digest_space
#print axioms input_exact
#print axioms fallback_exact
#print axioms montgomery_exact
#print axioms param_exact
end Chord.ActionLinks
