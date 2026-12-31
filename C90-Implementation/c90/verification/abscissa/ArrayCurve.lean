import ArrayChecks
import ProjectiveProfiles

/-! Composition of the public character test and start_curve with the
    digit bridge. The input coefficient occupies the full capacity.
    A range check precedes conversion to the active prefix. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords
open Chord.Affine

variable {h : ℕ} {c : FieldCtx h} {xs ys : Digits} {a : ℕ} {x : R h}

def Encodes (c : FieldCtx h) (P : Point) (D : Pair h) :=
  Represents c P.1 D.1 ∧ Represents c P.2 D.2

def square (c : FieldCtx h) (xs : Digits) := mul c xs xs

theorem square_exact (rx : Represents c xs x) : Represents c (square c xs) (x^2) := by
  rw [sq]
  exact encoded_mul rx rx

def start (k : Constants c) (xs : Digits) :=
  (halve c (halve c (add c xs (two k))), k.unit)

theorem start_exact (k : Constants c) (rx : Represents c xs x) :
    Encodes c (start k xs) (Chord.Extracted.start_curve x) :=
  ⟨encoded_half (encoded_half (encoded_add rx (two_exact k))),unit_exact k⟩

def discriminant (k : Constants c) (xs : Digits) :=
  sub c (sub c (square c xs) (two k)) (two k)

theorem disc_exact (k : Constants c) (rx : Represents c xs x) :
    Represents c (discriminant k xs) (x^2-4) := by
  rw [show x^2-4 = x^2-2-2 by ring]
  exact encoded_sub (encoded_sub (square_exact rx) (two_exact k)) (two_exact k)

theorem square_iff (x : R h) : SquareClass x.val (2*h+1) ↔ ∃ z : R h, z^2 = x := by
  constructor
  · rintro ⟨z,e⟩
    refine ⟨z,ZMod.val_injective _ ?_⟩
    rw [← Nat.cast_pow,ZMod.val_natCast,e,Nat.mod_eq_of_lt (ZMod.val_lt x)]
  · rintro ⟨z,rfl⟩
    refine ⟨z.val,?_⟩
    rw [Nat.mod_eq_of_lt (ZMod.val_lt (z^2)),← ZMod.val_natCast,Nat.cast_pow,
        ZMod.natCast_zmod_val]

def gate (k : Constants c) (xs : Digits) :=
  digitLeg c.U c.B c.cap c.f c.ps k.unit (discriminant k xs) c.leg

variable [Fact (2*h+1).Prime]

theorem gate_exact (k : Constants c) (rx : Represents c xs x) :
    (gate k xs = 0 ↔ x^2-4=0) ∧
    (gate k xs = 1 ↔ x^2-4≠0 ∧ ∃ z : R h, z^2=x^2-4) ∧
    (gate k xs = -1 ↔ Admissible x) := by
  have r := disc_exact k rx
  have codes := character_digits c.width c.spec c.hp c.len c.pm
    r.1 k.active (encoding_eq r) k.val
  simp only [Nat.mod_eq_of_lt (ZMod.val_lt _),ne_eq,ZMod.val_eq_zero,square_iff] at codes
  refine ⟨codes.1,codes.2.1,Iff.trans codes.2.2 ?_⟩
  constructor
  · exact fun hz z e => hz.2 ⟨z,e⟩
  · intro non
    refine ⟨?_,fun ⟨z,e⟩ => non z e⟩
    exact fun eq => non 0 (by rw [eq]; ring)

theorem singular_gate (k : Constants c) (rx : Represents c xs x)
    (singular : x=2 ∨ x= -2) : gate k xs = 0 := by
  apply (gate_exact k rx).1.mpr
  rcases singular with rfl|rfl <;> ring

def decode (c : FieldCtx h) (a : ℕ) : R h :=
  (a : R h) / (↑(c.B^c.n) : R h)

theorem denom (c : FieldCtx h) : (↑(c.B^c.n) : R h) ≠ 0 := by
  have p := (Fact.out : (2*h+1).Prime).two_le
  intro z
  have e := congrArg ZMod.val z
  rw [ZMod.val_natCast,ZMod.val_zero] at e
  have eq : encode (c.B^c.n) (2*h+1) 1 = 0 := by rw [encode,Nat.mul_one,e]
  have zero := (zero_status c.spec.layout.2.2.2.2.2.2.2.1).mp eq
  rw [Nat.mod_eq_of_lt (by omega : 1 < 2*h+1)] at zero
  contradiction

theorem decode_unique (rx : Represents c xs x) : decode c (number c.B xs) = x := by
  rw [decode,div_eq_iff (denom c),mul_comm x]
  exact rx.2

theorem canonical_input (hx : Chord.C90.ZWords.Words c xs a) (lt : a < 2*h+1) :
    padded c.cap (xs.take c.n) = xs ∧ Represents c (xs.take c.n) (decode c a) := by
  have fit : c.n ≤ xs.length := hx.size.symm ▸ c.spec.layout.2.2.2.1
  have room := c.spec.layout.2.2.2.2.2.1
  have small : number c.B xs < c.B^c.n := by rw [hx.val]; omega
  have prefixOK := active_prefix c.spec.layout.2.1 hx.limbs fit small
  have eq : number c.B (xs.take c.n) = a := prefixOK.2.2.1.trans hx.val
  refine ⟨by rw [← hx.size]; exact prefixOK.2.2.2,
    ⟨prefixOK.1,prefixOK.2.1,by rw [eq]; exact lt⟩,?_⟩
  rw [eq,decode,mul_comm (↑(c.B^c.n) : R h),div_mul_cancel₀ _ (denom c)]

theorem start_ratio (k : Constants c) (rx : Represents c xs x) :
    Encodes c (start k xs) ((x+2)/4,1) := by
  rw [← start_normalized x (two_ne c.spec.layout.2.2.2.2.1)]
  exact start_exact k rx

#print axioms square_exact
#print axioms start_exact
#print axioms disc_exact
#print axioms square_iff
#print axioms gate_exact
#print axioms singular_gate
#print axioms denom
#print axioms decode_unique
#print axioms canonical_input
#print axioms start_ratio
end Chord.Abscissa.Array
