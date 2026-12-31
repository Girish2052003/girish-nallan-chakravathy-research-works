import Chord
import Arrays
import PublicBits

/-! A representation relation between little-endian arrays of Montgomery
    digits and the odd-modulus ring used in assurance/formal/Chord.lean.
    Width is a statement about unsigned arithmetic, and Profile records
    the concrete context checks. No extra field cancellation axiom. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

structure FieldCtx (h : ℕ) where
  U : ℕ
  B : ℕ
  n : ℕ
  cap : ℕ
  f : ℕ
  one : ℕ
  rr : ℕ
  inv : String
  leg : String
  ps : List ℕ
  width : Width U B
  spec : Profile B n cap f (2*h+1) one rr inv leg
  hp : good B ps
  len : ps.length=n
  pm : number B ps=2*h+1

variable {h : ℕ}

abbrev Fits (c : FieldCtx h) (xs : List ℕ) := Active c.B c.n (2*h+1) xs

def Represents (c : FieldCtx h) (xs : List ℕ) (x : R h) :=
  Fits c xs ∧ (number c.B xs : R h) = ↑(c.B^c.n) * x

def add (c : FieldCtx h) := digitAdd c.U c.B c.ps
def sub (c : FieldCtx h) := digitSub c.U c.B c.ps
def halve (c : FieldCtx h) := digitHalf c.U c.B c.ps
def mul (c : FieldCtx h) := digitMul c.U c.B c.f c.ps

variable {c : FieldCtx h} {xs ys : List ℕ} {x y : R h}

theorem encoding_eq (rx : Represents c xs x) :
    number c.B xs = encode (c.B^c.n) (2*h+1) x.val := by
  have eq := rx.2
  rw [← ZMod.natCast_zmod_val x,← Nat.cast_mul] at eq
  have vals := congrArg ZMod.val eq
  rw [ZMod.val_natCast,Nat.mod_eq_of_lt rx.1.small,ZMod.val_natCast] at vals
  exact vals

theorem encoded_add (rx : Represents c xs x) (ry : Represents c ys y) :
    Represents c (add c xs ys) (x+y) := by
  have out := array_add c.width c.spec c.hp c.len c.pm rx.1 ry.1
  refine ⟨out.1,?_⟩
  rw [add,out.2,ZMod.natCast_mod,Nat.cast_add,rx.2,ry.2,mul_add]

theorem encoded_sub (rx : Represents c xs x) (ry : Represents c ys y) :
    Represents c (sub c xs ys) (x-y) := by
  have out := array_sub c.width c.spec c.hp c.len c.pm rx.1 ry.1
  have bound : number c.B ys≤number c.B xs+(2*h+1) := by have := ry.1.small; omega
  refine ⟨out.1,?_⟩
  rw [sub,out.2,ZMod.natCast_mod,Nat.cast_sub bound,Nat.cast_add,
      ZMod.natCast_self,add_zero,rx.2,ry.2,mul_sub]

theorem encoded_half (rx : Represents c xs x) :
    Represents c (halve c xs) (Chord.half x) := by
  have out := array_half c.width c.spec c.hp c.len c.pm rx.1
  have eq := congrArg (fun z : ℕ => (z : R h)) out.2
  change (((2 * number c.B (halve c xs)) % (2*h+1) : ℕ) : R h) = ↑(number c.B xs) at eq
  rw [ZMod.natCast_mod,Nat.cast_mul,Nat.cast_two,rx.2] at eq
  refine ⟨out.1,?_⟩
  rw [Chord.half,← mul_assoc,← eq,mul_comm (2 : R h),mul_assoc,Chord.inv_two,mul_one]

theorem encoded_mul (rx : Represents c xs x) (ry : Represents c ys y) :
    Represents c (mul c xs ys) (x*y) := by
  have out := array_mul c.width c.spec c.hp c.len c.pm rx.1 ry.1
  have proof := out.2
  rw [encoding_eq rx,encoding_eq ry] at proof
  refine ⟨out.1,?_⟩
  rw [mul,c.spec.multiply proof,encode,ZMod.natCast_mod,Nat.cast_mul,Nat.cast_mul,
      ZMod.natCast_zmod_val,ZMod.natCast_zmod_val]

theorem enter_exact (raw : Fits c xs) (val : number c.B xs=x.val)
    (rr : Fits c ys) (rrVal : number c.B ys=c.rr) :
    Represents c (mul c xs ys) x := by
  have out := array_mul c.width c.spec c.hp c.len c.pm raw rr
  have proof := out.2
  rw [val,rrVal] at proof
  refine ⟨out.1,?_⟩
  rw [mul,c.spec.enter proof,encode,ZMod.natCast_mod,Nat.cast_mul,ZMod.natCast_zmod_val]

theorem leave_exact (rx : Represents c xs x)
    (one : Fits c ys) (oneVal : number c.B ys=1) :
    Fits c (mul c xs ys) ∧ number c.B (mul c xs ys) = x.val := by
  have out := array_mul c.width c.spec c.hp c.len c.pm rx.1 one
  have proof := out.2
  rw [encoding_eq rx,oneVal] at proof
  exact ⟨out.1,(c.spec.leave proof).trans (Nat.mod_eq_of_lt (ZMod.val_lt x))⟩

theorem encoded_zero (zero : Fits c xs) (val : number c.B xs=0) :
    Represents c xs 0 :=
  ⟨zero,by rw [val,Nat.cast_zero,mul_zero]⟩

theorem mont_unique (rx : Represents c xs x) (ry : Represents c ys x) : xs=ys := by
  exact unique_digits rx.1.limbs ry.1.limbs (rx.1.size.trans ry.1.size.symm)
    ((encoding_eq rx).trans (encoding_eq ry).symm)

#print axioms encoding_eq
#print axioms encoded_add
#print axioms encoded_sub
#print axioms encoded_half
#print axioms encoded_mul
#print axioms enter_exact
#print axioms leave_exact
#print axioms encoded_zero
#print axioms mont_unique
end Chord.C90.ZWords
