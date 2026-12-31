import DigitPower

/-! The two public repeated-doubling loops in ch_init. Once the prelude
    has produced z = 1, each loop runs words * CH_W iterations. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def repeatDouble (U B : Nat) (ps z : List Nat) : Nat → List Nat
  | 0 => z
  | k+1 =>
    let t := repeatDouble U B ps z k
    digitAdd U B ps t t

variable {U B n cap f p one rr bits : Nat} {inv leg : String}
variable {ps z : List Nat}

theorem array_double (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (start : Active B n p z) :
    let out := digitAdd U B ps z z
    Active B n p out ∧ number B out = (number B z*2)%p := by
  have zl := start.size.trans len.symm
  have agg := add_eq w hp start.limbs start.limbs zl zl
  have num := agg.2.2
  rw [len,pm] at num
  have math := spec.add start.small start.small
  exact ⟨⟨agg.1.trans len,agg.2.1,by rw [num]; exact math.1⟩,
    by rw [num,math.2,Nat.mul_two]⟩

theorem doubles_exact (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (start : Active B n p z) (k : Nat) :
    let out := repeatDouble U B ps z k
    Active B n p out ∧ number B out = (number B z*2^k)%p := by
  induction k with
  | zero =>
    simp [repeatDouble,start,Nat.mod_eq_of_lt start.small]
  | succ k ih =>
    have step := array_double w spec hp len pm ih.1
    refine ⟨step.1,?_⟩
    rw [repeatDouble,step.2,ih.2,Nat.mod_mul_mod,Nat.pow_succ,Nat.mul_assoc]

theorem context_values (w : Width U B) (spec : Profile B n cap f p one rr inv leg)
    (hp : good B ps) (len : ps.length=n) (pm : number B ps=p)
    (start : Active B n p z) (initial : number B z=1) (radix : B=2^bits) :
    let u := repeatDouble U B ps z (n*bits)
    let v := digitAdd U B ps u u
    let r := repeatDouble U B ps u (n*bits)
    Active B n p u ∧ number B u=one ∧
    Active B n p v ∧ number B v=(2*B^n)%p ∧
    Active B n p r ∧ number B r=rr := by
  have fst := doubles_exact w spec hp len pm start (n*bits)
  have snd := array_double w spec hp len pm fst.1
  have fin := doubles_exact w spec hp len pm fst.1 (n*bits)
  obtain ⟨_,_,_,_,_,_,_,_,rone,r2⟩ := spec.layout
  have pow : 2^(n*bits) = B^n := by rw [radix,Nat.mul_comm n bits,Nat.pow_mul]
  have first := fst.2
  rw [initial,Nat.one_mul,pow] at first
  refine ⟨fst.1,first.trans rone.symm,snd.1,?_,fin.1,?_⟩
  · rw [snd.2,first,Nat.mod_mul_mod,Nat.mul_comm]
  · rw [fin.2,first,pow,Nat.mod_mul_mod,r2]

#print axioms array_double
#print axioms doubles_exact
#print axioms context_values
end Chord.C90.Limbs
