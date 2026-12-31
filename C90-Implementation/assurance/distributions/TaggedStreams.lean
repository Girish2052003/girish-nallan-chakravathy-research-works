import RawBytes
import FOPremises

/-! The finite joint distribution obtained by giving each distinct
    framed G/H input an independent ideal stream of the longer width.
    G consumes all bytes, then drops unused high bits. H uses its first
    32 bytes. No claim about the concrete SHAKE256 permutation is made. -/
namespace Chord.Tagged
open Chord.RawBytes Chord.Counting Chord.Tapes Chord.DistributionProfile Chord.FO ChordWire
open scoped Classical
noncomputable section

variable {I A B U R S Y : Type}

def separate (I : Type) (left : U ≃ A × R) (right : U ≃ B × S) :
    ((I ⊕ I) → U) ≃ ((I → A) × (I → B)) × ((I → R) × (I → S)) :=
  (Equiv.sumArrowEquivProdArrow I I U).trans
    ((Equiv.prodCongr (IdealTable.tablePair I left) (IdealTable.tablePair I right)).trans
      (Equiv.prodProdProdComm _ _ _ _))

theorem split_law [Fintype I] [DecidableEq I] [Fintype A] [Fintype B] [Fintype U]
    [Fintype R] [Fintype S] [Nonempty R] [Nonempty S]
    (left : U ≃ A × R) (right : U ≃ B × S) (f : ((I → A) × (I → B)) → Y) (y : Y) :
    mass (fun t : (I ⊕ I) → U =>
      f ((fun i => (left (t (.inl i))).1),(fun i => (right (t (.inr i))).1))) y = mass f y :=
  trim_preserves (separate I left right) f y

variable (d : Params) (v : Valid d) (mask : Masked d)

abbrev Address := Msg d.h ⊕ Msg d.h
abbrev Stream := Block d.gw
abbrev Table := Address d → Stream d

def name (mask : Masked d) (u : Digit d.h) : Address d → Bytes
  | .inl m => input ⟨d.t,mask.label⟩ 71 d.pw d.mw u m
  | .inr m => input ⟨d.t,mask.label⟩ 72 d.pw d.mw u m

include v in
theorem addresses (u : Digit d.h) : Function.Injective (name d mask u) := by
  intro i j eq
  cases i with
  | inl m =>
    cases j with
    | inl m' =>
      have t := (input_names ⟨d.t,mask.label⟩ ⟨d.t,mask.label⟩ 71 71 u u m m'
        v.pkFits v.msgFits).mp eq
      exact congrArg Sum.inl t.2.2.2
    | inr m' =>
      exact (distinct_purposes (pw := d.pw) (mw := d.mw) ⟨d.t,mask.label⟩ u u m m' eq).elim
  | inr m =>
    cases j with
    | inl m' =>
      exact (distinct_purposes (pw := d.pw) (mw := d.mw) ⟨d.t,mask.label⟩ u u m' m eq.symm).elim
    | inr m' =>
      have t := (input_names ⟨d.t,mask.label⟩ ⟨d.t,mask.label⟩ 72 72 u u m m'
        v.pkFits v.msgFits).mp eq
      exact congrArg Sum.inr t.2.2.2

def gPart (v : Valid d) : Stream d ≃ Coin d.n d.s × Fin (2^d.gDiscard) :=
  (raw v.gWidth).trans (slice _ _ _)

theorem keyDimension (mask : Masked d) :
    2^256 * 256^(d.gw-32) = 256^d.gw := by
  rw [show (2:ℕ)^256 = 256^32 by decide +kernel,Nat.mul_comm]
  exact Nat.pow_sub_mul_pow _ mask.stream

def hPart (mask : Masked d) : Stream d ≃ Key × Fin (256^(d.gw-32)) :=
  (raw (keyDimension d mask)).trans (radix _ _ (Nat.pow_pos (by decide)))

theorem h_prefix (x : Stream d) :
    (hPart d mask x).1.val = decode x.val / 256^(d.gw-32) := rfl

theorem g_partition (x : Stream d) :
    let c := (gPart d v x).1
    c.1 = digits d.n ⟨(decode x.val/2^d.s)%16^d.n,Nat.mod_lt _ (Nat.pow_pos (by decide))⟩ ∧
    c.2.val = decode x.val%2^d.s :=
  coin_split (2^d.gDiscard) (raw v.gWidth x)

def selected (v : Valid d) (mask : Masked d) (t : Table d) :
    GTable d.h d.n d.s × HTable d.h :=
  ((fun m => (gPart d v (t (.inl m))).1),(fun m => (hPart d mask (t (.inr m))).1))

theorem tables (f : GTable d.h d.n d.s × HTable d.h → Y) (y : Y) :
    mass (fun t : Table d => f (selected d v mask t)) y = mass f y :=
  split_law (gPart d v) (hPart d mask) f y

theorem fixed_pair (x y : Msg d.h) (c : Coin d.n d.s) (k : Key) :
    mass (fun t : Table d => ((selected d v mask t).1 x,(selected d v mask t).2 y)) (c,k) =
      1 / (2^(4*d.n+d.s) : ℚ) * (1 / (2^256 : ℚ)) := by
  have z := tables d v mask (fun t => (t.1 x,t.2 y)) (c,k)
  exact z.trans (hash_slices x y c k)

#print axioms split_law
#print axioms addresses
#print axioms keyDimension
#print axioms h_prefix
#print axioms g_partition
#print axioms tables
#print axioms fixed_pair
end
end Chord.Tagged
