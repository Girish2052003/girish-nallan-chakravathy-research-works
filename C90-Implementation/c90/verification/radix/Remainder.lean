import ByteMemory
import LimbScan

/-! The pop remainder is a full-capacity limb array. B and U are the
    limb and unsigned-long radices. The digit radix is number B base. -/
namespace Chord.C90.Radix
open ChordWire Chord.ByteOps Chord.C90.Montgomery Chord.C90.Limbs

structure Base (U B : Nat) (base : List Nat) : Prop where
  width : 2*B≤U
  cut : B*2 ∣ U
  even : B%2=0
  size : 0<base.length
  valid : good B base
  pos : 0<number B base
  room : 2*number B base≤B^base.length

structure Rem (B : Nat) (base v : List Nat) : Prop where
  len : v.length=base.length
  valid : good B v
  small : number B v<number B base

def inject (bit : Nat) : List Nat → List Nat
  | [] => []
  | d::ds => (d ||| bit)::ds

def advance (U B : Nat) (base : List Nat) (q : Nat) (v : List Nat) (bit : Nat) :=
  let doubled := Limbs.scan (addColumn U B) v v 0
  let t := inject bit doubled.1
  let diff := Limbs.scan (subColumn U B) t base 0
  let ge := 1-diff.2
  (2*q+ge, if ge=1 then diff.1 else t)

variable {U B d bit : Nat} {base v : List Nat}

theorem or_even (even : d%2=0) (one : bit<2) : d ||| bit = d + bit := by
  have div : (d ||| bit)/2 = d/2 := by
    rw [Nat.or_div_two,Nat.div_eq_of_lt one,Nat.or_zero]
  have low : (d ||| bit)%2=bit := by
    change (d ||| bit)%2^1=bit
    rw [Nat.or_mod_two_pow]
    change d%2 ||| bit%2 = _
    rw [even,Nat.zero_or,Nat.mod_eq_of_lt one]
  omega

theorem inject_exact (even : B%2=0) (one : bit<2)
    (size : 0<v.length) (ok : good B v) (zero : number B v%2=0) :
    (inject bit v).length=v.length ∧ good B (inject bit v) ∧
    number B (inject bit v)=number B v+bit := by
  cases v with
  | nil => simp at size
  | cons d ds =>
    have parity : d%2=0 := by
      have low := low_digit ok
      change d = _ at low
      rw [low,Nat.mod_mod_of_dvd _ (Nat.dvd_of_mod_eq_zero even)]
      exact zero
    simp only [good,List.forall_mem_cons] at ok
    rw [inject,or_even parity one]
    refine ⟨rfl,?_,?_⟩
    · simp only [good,List.forall_mem_cons]
      exact ⟨by have := ok.1; omega,ok.2⟩
    · rw [number,number]
      omega

theorem shifted (ctx : Base U B base) (rem : Rem B base v) (one : bit<2) :
    let t := inject bit (Limbs.scan (addColumn U B) v v 0).1
    t.length=base.length ∧ good B t ∧ number B t=2*number B v+bit ∧
    number B t<2*number B base := by
  have fit : number B v + number B v < B^v.length := by
    rw [rem.len]
    have := rem.small
    have := ctx.room
    omega
  have work := scan_plus ctx.width rem.valid rem.valid rfl (show 0<2 by decide)
  have val := (scan_plus_packed ctx.width rem.valid rem.valid rfl).1
  rw [packedPlus,Nat.mod_eq_of_lt fit] at val
  have len := work.1.trans rem.len
  have high := inject_exact ctx.even one (by rw [len]; exact ctx.size) work.2.1
    (by rw [val]; omega)
  refine ⟨high.1.trans len,high.2.1,?_,?_⟩
  · rw [high.2.2,val]; omega
  · rw [high.2.2,val]
    have := rem.small
    omega

theorem advance_exact (ctx : Base U B base) (rem : Rem B base v) (one : bit<2)
    (q : Nat) :
    let out := advance U B base q v bit
    Rem B base out.2 ∧ (out.1,number B out.2) = ByteOps.next (number B base) q (number B v) bit := by
  let t := inject bit (Limbs.scan (addColumn U B) v v 0).1
  have input := shifted ctx rem one
  have len : t.length=base.length := input.1
  have ok : good B t := input.2.1
  have val : number B t=2*number B v+bit := input.2.2.1
  have bound : number B t<2*number B base := input.2.2.2
  have work := scan_minus ctx.width ctx.cut ok ctx.valid len (show 0<2 by decide)
  have diff := scan_minus_packed ctx.width ctx.cut ok ctx.valid len
  unfold advance ByteOps.next
  dsimp only
  rw [diff.2,← val]
  by_cases lt : number B t < number B base
  · simp only [lt,if_true,Nat.sub_self,Nat.zero_ne_one,if_false,Nat.add_zero]
    exact ⟨⟨len,ok,lt⟩,rfl⟩
  · simp only [lt,if_false,Nat.sub_zero,if_true]
    have eq := diff.1
    rw [no_borrow (digits_bound ok) (by omega)] at eq
    exact ⟨⟨work.1.trans len,work.2.1,by rw [eq]; omega⟩,by rw [eq]⟩

#print axioms or_even
#print axioms inject_exact
#print axioms shifted
#print axioms advance_exact
#print axioms Base
#print axioms Rem
#print axioms inject
#print axioms advance
end Chord.C90.Radix
