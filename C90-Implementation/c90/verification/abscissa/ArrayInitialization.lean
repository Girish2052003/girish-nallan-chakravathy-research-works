import ArrayFactors
import Concrete

/-! Ordinary order-minus-one, word counts and context initialization.
    All data stored here are values. The Hensel recurrence uses unsigned
    wrap before each low-limb projection. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords

variable {h : ℕ} {c : FieldCtx h} {qs : List ℕ}

def modulusArray (c : FieldCtx h) (qs : List ℕ) :=
  isub c (order c qs) (scalarOne c)

theorem modulus_exact (fac : Factors c qs) :
    modulusArray c qs = padded c.cap c.ps := by
  have sub := words_sub (order_exact fac) (scalar_one c) (by omega)
  have ps := words_pad (c:=c) c.hp c.len c.pm
  exact unique_digits sub.limbs ps.limbs (sub.size.trans ps.size.symm)
    (sub.val.trans ps.val.symm)

def count (c : FieldCtx h) (qs : List ℕ) :=
  Words.bits (width c) (modulusArray c qs)

theorem count_exact (fac : Factors c qs) :
    count c qs = Words.wordBits (2*h+1) := by
  have w := width_exact c
  have ps := words_pad (c:=c) c.hp c.len c.pm
  rw [count,modulus_exact fac]
  have ok := ps.limbs
  have val := ps.val
  generalize padded c.cap c.ps = xs at *
  rw [w.2] at ok val
  rw [Words.count_exact ok,val]

def hensel (U B low : ℕ) : ℕ → ℕ
  | 0 => 1
  | k+1 =>
    let u := hensel U B low k
    (u * ((2 + U - (low * u)%U)%U))%U%B

def lowFactor (c : FieldCtx h) (low : ℕ) :=
  ((c.U - hensel c.U c.B low (if width c=16 then 4 else 5)) % c.U) % c.B

def Shape (c : FieldCtx h) (bits : ℕ) : Prop :=
  (∃ j, bits=j+1 ∧ 2^j ≤ 2*h+1 ∧ 2*h+1 < 2^(j+1)) ∧
  (bits+width c-1)/width c = c.n ∧ bits+2 ≤ c.n*width c ∧
  (1030+width c-1)/width c=c.cap ∧ lowFactor c ((2*h+1)%c.B) = c.f

/-- A directly decidable version of Shape for large numeric fields. -/
def LayoutAt (c : FieldCtx h) (j : ℕ) : Prop :=
  2^j ≤ 2*h+1 ∧ 2*h+1 < 2^(j+1) ∧
  ((j+1)+width c-1)/width c=c.n ∧ (j+1)+2 ≤ c.n*width c ∧
  (1030+width c-1)/width c=c.cap ∧ lowFactor c ((2*h+1)%c.B) = c.f

theorem layout_shape {j : ℕ} (size : LayoutAt c j) : Shape c (j+1) :=
  ⟨⟨j,rfl,size.1,size.2.1⟩,size.2.2⟩

theorem initialized_layout {bits : ℕ} (fac : Factors c qs) (shape : Shape c bits) :
    count c qs = bits ∧
    (count c qs+width c-1)/width c = c.n ∧ count c qs+2 ≤ c.n*width c ∧
    (1030+width c-1)/width c=c.cap ∧ lowFactor c ((modulusArray c qs).headD 0) = c.f := by
  have ps := words_pad (c:=c) c.hp c.len c.pm
  have fits : Words.Fits (2*h+1) bits := Or.inr shape.1
  have e := (count_exact fac).trans ((Words.word_bounds _).unique fits)
  rw [e,modulus_exact fac,low_digit ps.limbs,ps.val]
  exact ⟨rfl,shape.2⟩

def plainOne (c : FieldCtx h) := padded c.n [1]

theorem plain_one (c : FieldCtx h) :
    Chord.C90.ZWords.Fits c (plainOne c) ∧ number c.B (plainOne c) = 1 := by
  have ok : good c.B [1] := by simp [good]; have := c.width.word; omega
  have pos := c.spec.layout.2.2.1
  have pad := pad_exact c.spec.layout.2.1 ok (show [1].length ≤ c.n by simp; omega)
  have val : number c.B (plainOne c) = 1 := by rw [plainOne,pad.2.2]; simp [number]
  exact ⟨⟨pad.1,pad.2.1,by rw [val]; exact c.spec.prime.1⟩,val⟩

def initRound (c : FieldCtx h) (xs : Digits) : ℕ → Digits
  | 0 => xs
  | n+1 =>
    let prev := initRound c xs n
    add c prev prev

theorem round_exact {xs : Digits} (ok : Chord.C90.ZWords.Fits c xs) (n : ℕ) :
    Chord.C90.ZWords.Fits c (initRound c xs n) ∧
    number c.B (initRound c xs n) = (number c.B xs * 2^n)%(2*h+1) := by
  induction n with
  | zero => simp [initRound,ok,Nat.mod_eq_of_lt ok.small]
  | succ n ih =>
    have step := array_add c.width c.spec c.hp c.len c.pm ih.1 ih.1
    refine ⟨step.1,?_⟩
    rw [initRound,add,step.2,← Nat.mul_two,ih.2,Nat.mod_mul_mod,Nat.pow_succ,Nat.mul_assoc]

def initUnit (c : FieldCtx h) := initRound c (plainOne c) (c.n * width c)

theorem init_unit (c : FieldCtx h) :
    Chord.C90.ZWords.Fits c (initUnit c) ∧ number c.B (initUnit c) = c.one := by
  have r := round_exact (plain_one c).1 (c.n*width c)
  have eq := r.2
  rw [(plain_one c).2,Nat.one_mul,Nat.mul_comm c.n, Nat.pow_mul,← (width_exact c).2,Nat.mul_comm (width c) c.n] at eq
  exact ⟨r.1,eq.trans c.spec.layout.2.2.2.2.2.2.2.2.1.symm⟩

def initialized (c : FieldCtx h) : Constants c := ⟨initUnit c,(init_unit c).1,(init_unit c).2⟩

theorem init_constants (c : FieldCtx h) :
    Represents c (initialized c).unit 1 ∧ Represents c (two (initialized c)) 2 ∧
    let rr := initRound c (initialized c).unit (c.n * width c)
    Chord.C90.ZWords.Fits c rr ∧ number c.B rr = c.rr := by
  have r := round_exact (initialized c).active (c.n*width c)
  have eq := r.2
  rw [(initialized c).val,c.spec.layout.2.2.2.2.2.2.2.2.1,
      Nat.mul_comm c.n,Nat.pow_mul,← (width_exact c).2,Nat.mod_mul_mod,Nat.mul_comm (width c) c.n] at eq
  exact ⟨unit_exact _,two_exact _,r.1,eq.trans c.spec.layout.2.2.2.2.2.2.2.2.2.symm⟩

#print axioms modulus_exact
#print axioms count_exact
#print axioms layout_shape
#print axioms initialized_layout
#print axioms plain_one
#print axioms round_exact
#print axioms init_unit
#print axioms init_constants
end Chord.Abscissa.Array
