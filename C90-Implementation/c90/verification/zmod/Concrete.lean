import ApplyPad
import Schedules

/-! Canonical witnesses for the arithmetic interface. Every concrete
    Profile has actual arrays for the modulus and constants. Every element
    of the abstract message space has a full-capacity representation. -/
namespace Chord.C90.ZWords
open Chord.C90.Montgomery Chord.C90.Limbs

def unpack (B : ℕ) : ℕ → ℕ → List ℕ
  | 0, _ => []
  | n+1, x => x%B :: unpack B n (x/B)

theorem unpack_exact {B n x : ℕ} (hb : 0<B) (fit : x<B^n) :
    (unpack B n x).length=n ∧ good B (unpack B n x) ∧ number B (unpack B n x)=x := by
  induction n generalizing x with
  | zero =>
    have : x=0 := by simpa using fit
    subst x
    simp [unpack,good,number]
  | succ k ih =>
    rw [Nat.pow_succ] at fit
    have rest := ih ((Nat.div_lt_iff_lt_mul hb).2 fit)
    rw [unpack]
    refine ⟨by simp [rest.1],?_,?_⟩
    · simp only [good,List.forall_mem_cons]
      exact ⟨Nat.mod_lt _ hb,rest.2.1⟩
    · rw [number,rest.2.2,Nat.mod_add_div]

def contextOf {U B n cap f p one rr : ℕ} {inv leg : String}
    (w : Width U B) (spec : Profile B n cap f p one rr inv leg) : FieldCtx (p/2) := by
  have room := spec.layout.2.2.2.2.2.1
  have h4 := spec.layout.2.2.2.2.1
  have odd : 2*(p/2)+1=p := by omega
  have result := unpack_exact spec.layout.2.1 (by omega : p<B^n)
  exact ⟨U,B,n,cap,f,one,rr,inv,leg,unpack B n p,w,by rw [odd]; exact spec,
    result.2.1,result.1,result.2.2.trans odd.symm⟩

variable {h : ℕ}

theorem fit_word (c : FieldCtx h) {x : ℕ} (small : x<2*h+1) :
    Fits c (unpack c.B c.n x) ∧ number c.B (unpack c.B c.n x)=x := by
  have layout := c.spec.layout
  have room := layout.2.2.2.2.2.1
  have words := unpack_exact layout.2.1 (by omega : x<c.B^c.n)
  exact ⟨⟨words.1,words.2.1,by rw [words.2.2]; exact small⟩,words.2.2⟩

def constantsOf (c : FieldCtx h) : Constants c := by
  have pos := c.spec.prime.1
  have zero := fit_word c (show 0<2*h+1 by omega)
  have unit := fit_word c (show 1<2*h+1 by omega)
  have rr : c.rr<2*h+1 := by
    rw [c.spec.layout.2.2.2.2.2.2.2.2.2]
    exact Nat.mod_lt _ (by omega)
  have square := fit_word c rr
  have space := capacity c
  have mod := unpack_exact c.spec.layout.2.1 (by omega : h+1<c.B^c.cap)
  exact ⟨_,unit.1,unit.2,_,zero.1,zero.2,_,square.1,square.2,_,
    ⟨mod.1,mod.2.1,mod.2.2⟩⟩

def encodedArray (c : FieldCtx h) (x : R h) :=
  unpack c.B c.n (encode (c.B^c.n) (2*h+1) x.val)

theorem encoded_witness (c : FieldCtx h) (x : R h) : Represents c (encodedArray c x) x := by
  have small : encode (c.B^c.n) (2*h+1) x.val < 2*h+1 := Nat.mod_lt _ (by omega)
  have fit := fit_word c small
  refine ⟨fit.1,?_⟩
  rw [encodedArray,fit.2,encode,ZMod.natCast_mod,Nat.cast_mul,ZMod.natCast_zmod_val]

def digitArray (c : FieldCtx h) (x : Digit h) := unpack c.B c.cap x.val

theorem plain_witness (c : FieldCtx h) (x : Digit h) : Plain c (digitArray c x) x := by
  have room := capacity c
  have val := ZMod.val_lt x
  have fit := unpack_exact c.spec.layout.2.1 (by omega : x.val<c.B^c.cap)
  exact ⟨fit.1,fit.2.1,fit.2.2⟩

def messageArray (c : FieldCtx h) (m : Msg h) := (digitArray c m.1,digitArray c m.2)

theorem message_witness (c : FieldCtx h) (m : Msg h) : Message c (messageArray c m) m :=
  ⟨plain_witness c m.1,plain_witness c m.2⟩

/-- Instantiations include tiny, 128, 192, 256 for each tested unsigned
    layout. The UInt64 and UInt32 accumulator widths are distinguished. -/
def concreteFields : List (Σ h, FieldCtx h) :=
  [⟨_,contextOf widths.1 profile0_32⟩,⟨_,contextOf widths.1 profile128_32⟩,
   ⟨_,contextOf widths.1 profile192_32⟩,⟨_,contextOf widths.1 profile256_32⟩,
   ⟨_,contextOf widths.2.1 profile0_16⟩,⟨_,contextOf widths.2.1 profile128_16⟩,
   ⟨_,contextOf widths.2.1 profile192_16⟩,⟨_,contextOf widths.2.1 profile256_16⟩,
   ⟨_,contextOf widths.2.2 profile0_16⟩,⟨_,contextOf widths.2.2 profile128_16⟩,
   ⟨_,contextOf widths.2.2 profile192_16⟩,⟨_,contextOf widths.2.2 profile256_16⟩]

#print axioms unpack_exact
#print axioms contextOf
#print axioms fit_word
#print axioms constantsOf
#print axioms encoded_witness
#print axioms plain_witness
#print axioms message_witness
#print axioms concreteFields
end Chord.C90.ZWords
