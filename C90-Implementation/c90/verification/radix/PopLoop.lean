import Remainder
import AppendLoop

namespace Chord.C90.Radix
open ChordWire Chord.ByteOps Chord.C90.Montgomery Chord.C90.Limbs

def eight (U B : Nat) (base v : List Nat) (a : Byte) : Nat → Nat × List Nat
  | 0 => (0,v)
  | k+1 =>
    let s := eight U B base v a k
    advance U B base s.1 s.2 ((a.val >>> (7-k)) &&& 1)

/-- The input and quotient share a big-endian buffer. A store takes place
    only after all eight bits of the original byte have been consumed. -/
def bytes (U B : Nat) (base : List Nat) :
    Nat → Nat → Bytes → List Nat → Bytes × List Nat
  | 0, _, data, v => (data,v)
  | k+1, i, data, v =>
    let r := eight U B base v (readAt data i) 8
    bytes U B base k (i+1) (data.set i (low r.1)) r.2

def popBytes (U B : Nat) (base : List Nat) (data : Bytes) :=
  bytes U B base data.length 0 data (List.replicate base.length 0)

variable {U B m b v k : Nat} {base reg : List Nat} {acc : Bytes}

theorem bit_index (a : Byte) (k : Nat) :
    ((a.val >>> (7-k)) &&& 1) = ((a.val/2^(7-k))%2) :=
  (bit_ops a.val (7-k)).2.2

theorem eight_exact (ctx : Base U B base) (rem : Rem B base reg) (a : Byte) (ke : k≤8) :
    let out := eight U B base reg a k
    Rem B base out.2 ∧ (out.1,number B out.2)=leading (number B base) (number B reg) a k ∧
    out.1 < 2^k := by
  induction k with
  | zero => exact ⟨rem,rfl,show 0<1 by decide⟩
  | succ k ih =>
    have prev := ih (by omega)
    have step := advance_exact ctx prev.1
      (show (a.val/2^(7-k))%2<2 by omega) (eight U B base reg a k).1
    have q := (leading_ok _ _ a _ rem.small ke).1
    rw [eight,bit_index,leading,← prev.2.1]
    dsimp only
    rw [leading,← prev.2.1,← step.2] at q
    exact ⟨step.1,step.2,q⟩

theorem bit_limits (ctx : Base U B base) (rem : Rem B base reg) (a : Byte) (ke : k<8) :
    let j := 8-k
    1≤j ∧ j≤8 ∧ j-1=7-k ∧ (eight U B base reg a k).1<128 ∧
    (eight U B base reg a (k+1)).1<256 := by
  have before := (eight_exact ctx rem a (show k≤8 by omega)).2.2
  have after := (eight_exact ctx rem a (show k+1≤8 by omega)).2.2
  have l := Nat.pow_le_pow_right (by decide : 0<2) (show k≤7 by omega)
  have r := Nat.pow_le_pow_right (by decide : 0<2) (show k+1≤8 by omega)
  exact ⟨by omega,by omega,by omega,Nat.lt_of_lt_of_le before l,Nat.lt_of_lt_of_le after r⟩

theorem divide_byte_eq (ctx : Base U B base) (rem : Rem B base reg) (a : Byte) :
    let r := eight U B base reg a 8
    Rem B base r.2 ∧ (low r.1,number B r.2)=divideByte (number B base) (number B reg) a := by
  have result := eight_exact ctx rem a (show 8≤8 by decide)
  refine ⟨result.1,?_⟩
  rw [divideByte,← result.2.1]

/-- At offset i the prefix holds completed quotient bytes and the suffix
    is the untouched dividend. The carried remainder represents the input
    prefix modulo the radix when the scan started from zero. -/
theorem bytes_frame (ctx : Base U B base) (rem : Rem B base reg) (pre ds : Bytes) :
    let out := bytes U B base ds.length pre.length (pre++ds) reg
    let ref := divide (number B base) (number B reg) ds
    Rem B base out.2 ∧ out.1=pre++ref.1 ∧ number B out.2=ref.2 := by
  induction ds generalizing reg pre with
  | nil => exact ⟨rem,by simp [bytes,divide],rfl⟩
  | cons d ds ih =>
    have first := divide_byte_eq ctx rem d
    have step := ih first.1 (pre ++ [low (eight U B base reg d 8).1])
    simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
    rw [List.length_cons,bytes,read_here,write_here,divide,← first.2]
    generalize eight U B base reg d 8 = y at step ⊢
    dsimp only at step ⊢
    exact step

theorem zero_register (ctx : Base U B base) :
    Rem B base (List.replicate base.length 0) := by
  have pos : 0<B := by
    cases base with
    | nil => exact False.elim (Nat.lt_irrefl _ ctx.size)
    | cons h t => have := ctx.valid h (by simp); omega
  have zero : ∀ n : Nat, number B (List.replicate n 0)=0 := by
    intro n
    induction n with
    | zero => rfl
    | succ n ih => simp [List.replicate_succ,number,ih]
  refine ⟨List.length_replicate ..,?_,by rw [zero]; exact ctx.pos⟩
  intro d mem
  rw [(List.mem_replicate.mp mem).2]
  exact pos

theorem initialized (B n : Nat) : number B (List.replicate n 0)=0 := by
  induction n with
  | zero => rfl
  | succ n ih => simp [List.replicate_succ,number,ih]

theorem pop_model (ctx : Base U B base) (acc : Bytes) :
    let out := popBytes U B base acc
    Rem B base out.2 ∧ (out.1,number B out.2) = pop (number B base) acc := by
  have result := bytes_frame ctx (zero_register ctx) [] acc
  simp only [List.length_nil,List.nil_append,initialized] at result
  exact ⟨result.1,Prod.ext result.2.1 result.2.2⟩

theorem quotient_and_remainder (ctx : Base U B base) (acc : Bytes) :
    let out := popBytes U B base acc
    out.1 = encode acc.length (decode acc / number B base) ∧
    number B out.2 = decode acc % number B base ∧ Rem B base out.2 := by
  have result := pop_model ctx acc
  have eq := result.2.trans (pop_value _ acc ctx.pos)
  exact ⟨congrArg Prod.fst eq,congrArg Prod.snd eq,result.1⟩

theorem append_pop (ctx : Base U B base) (radix : number B base=b)
    (fit : m≤acc.length) (size : b<256^m) (small : v<b)
    (room : b*decode acc+v<256^acc.length) :
    let data := appendBytes m b acc v
    let out := popBytes U B base data
    out.1=acc ∧ number B out.2=v ∧ Rem B base out.2 := by
  have result := pop_model ctx (appendBytes m b acc v)
  have eq := result.2
  rw [radix,append_model fit size small,pop_append b acc v small room] at eq
  rw [append_model fit size small] at result
  dsimp only
  rw [append_model fit size small]
  exact ⟨congrArg Prod.fst eq,congrArg Prod.snd eq,result.1⟩

#print axioms bit_index
#print axioms eight_exact
#print axioms bit_limits
#print axioms divide_byte_eq
#print axioms bytes_frame
#print axioms zero_register
#print axioms initialized
#print axioms pop_model
#print axioms quotient_and_remainder
#print axioms append_pop
#print axioms eight
#print axioms bytes
#print axioms popBytes
end Chord.C90.Radix
