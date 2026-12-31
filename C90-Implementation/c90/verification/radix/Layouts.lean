import PopLoop
import Serialization
import Certificates

namespace Chord.C90.Radix
open ChordWire Chord.ByteOps Chord.C90.Montgomery Chord.C90.Limbs Chord.Certificates

def Width (U B cap : Nat) :=
  (U=2^64 ∧ B=2^32 ∧ cap=33) ∨ (U=2^32 ∧ B=2^16 ∧ cap=65) ∨
  (U=2^64 ∧ B=2^16 ∧ cap=65)

/-- The three physical layouts and all wire capacities used at call sites.
    The digit bound for draw_message is b², which must itself fit. -/
def Dimensions (b m msg ct salt : Nat) :=
  0<b ∧ b<256^m ∧ 2*b≤2^1040 ∧ 0<m ∧ m≤129 ∧ m≤msg ∧ m≤ct ∧
  msg≤498 ∧ ct≤498 ∧ b*b<256^msg ∧ 2^salt*b^3 ≤ 256^ct

def baseOf (qs : List Nat) := (modulus qs+1)/2

theorem concrete_dimensions :
    Dimensions 210 1 2 4 8 ∧
    Dimensions (baseOf factors128) 65 130 250 (4*128+1-factors128.length) ∧
    Dimensions (baseOf factors192) 97 194 374 (4*192+1-factors192.length) ∧
    Dimensions (baseOf factors256) 129 258 498 (4*256+1-factors256.length) := by
  unfold Dimensions
  decide +kernel

variable {U B cap m msg ct salt b x : Nat} {base reg : List Nat}

theorem fitting (w : Width U B cap) :
    2*B≤U ∧ B*2 ∣ U ∧ B%2=0 ∧ 0<cap ∧ 2^1040≤B^cap := by
  rcases w with ⟨rfl,rfl,rfl⟩|⟨rfl,rfl,rfl⟩|⟨rfl,rfl,rfl⟩ <;> decide +kernel

theorem base_ready (w : Width U B cap) (dims : Dimensions b m msg ct salt)
    (len : base.length=cap) (ok : good B base) (val : number B base=b) :
    Base U B base := by
  obtain ⟨big,cut,even,size,fit⟩ := fitting w
  exact ⟨big,cut,even,by rw [len]; exact size,ok,by rw [val]; exact dims.1,
    by rw [val,len]; exact Nat.le_trans dims.2.2.1 fit⟩

/-- Canonical array representation of a nonnegative integer. -/
def limbs (B : Nat) : Nat → Nat → List Nat
  | 0,_ => []
  | n+1,x => x%B :: limbs B n (x/B)

theorem limb_value (hb : 0<B) (fit : x<B^cap) :
    let ds := limbs B cap x
    ds.length=cap ∧ good B ds ∧ number B ds=x := by
  induction cap generalizing x with
  | zero =>
    have : x=0 := by simpa using fit
    subst x
    simp [limbs,good,number]
  | succ n ih =>
    rw [Nat.pow_succ] at fit
    have low := ih ((Nat.div_lt_iff_lt_mul hb).2 fit)
    dsimp only [limbs]
    refine ⟨by simp [low.1],?_,?_⟩
    · simp only [good,List.forall_mem_cons]
      exact ⟨Nat.mod_lt _ hb,low.2.1⟩
    · rw [number,low.2.2,Nat.mod_add_div]

theorem reconstruct (ok : good B reg) :
    limbs B reg.length (number B reg) = reg := by
  induction reg with
  | nil => rfl
  | cons d ds ih =>
    simp only [good,List.forall_mem_cons] at ok
    rw [List.length_cons,limbs,number,Nat.add_mul_mod_self_left,Nat.mod_eq_of_lt ok.1,
        Nat.add_mul_div_left _ _ (by have := ok.1; omega : 0<B),Nat.div_eq_of_lt ok.1,
        Nat.zero_add,ih ok.2]

theorem concrete_base (w : Width U B cap) (dims : Dimensions b m msg ct salt) :
    Base U B (limbs B cap b) ∧ number B (limbs B cap b)=b := by
  have large : 0<B := by rcases w with ⟨_,rfl,_⟩|⟨_,rfl,_⟩|⟨_,rfl,_⟩ <;> decide
  have bound := (fitting w).2.2.2.2
  have size := dims.2.2.1
  have digit := limb_value large (by have := dims.1; omega : b<B^cap)
  exact ⟨base_ready w dims digit.1 digit.2.1 digit.2.2,digit.2.2⟩

theorem full_pop (ctx : Base U B base) (acc : Bytes) :
    popBytes U B base acc =
      (encode acc.length (decode acc / number B base),
       limbs B base.length (decode acc % number B base)) := by
  have result := quotient_and_remainder ctx acc
  have val := reconstruct result.2.2.valid
  rw [result.2.2.len,result.2.1] at val
  exact Prod.ext result.1 val.symm

theorem full_roundtrip (ctx : Base U B base) {acc : Bytes} {v : Nat}
    (fit : m≤acc.length) (size : number B base<256^m) (small : v<number B base)
    (room : number B base*decode acc+v<256^acc.length) :
    popBytes U B base (appendBytes m (number B base) acc v) =
      (acc,limbs B base.length v) := by
  have result := append_pop ctx rfl fit size small room
  have val := reconstruct result.2.2.valid
  rw [result.2.2.len,result.2.1] at val
  exact Prod.ext result.1 val.symm

#print axioms concrete_dimensions
#print axioms fitting
#print axioms base_ready
#print axioms limb_value
#print axioms reconstruct
#print axioms concrete_base
#print axioms full_pop
#print axioms full_roundtrip
#print axioms Width
#print axioms Dimensions
#print axioms baseOf
#print axioms limbs
end Chord.C90.Radix
