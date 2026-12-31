import Finalize
import CallModel

/-! Agreement of the post-division prefix and the squared-bound
byte with the radix byte-loop models. The API wrappers must deliver
the modeled helper outputs at the recorded addresses. -/
namespace Chord.C90.Trace.Reads
open ChordWire Chord.C90.Radix Chord.C90.Montgomery

def provided (s : Store) (start : Nat) (bs : Bytes) :=
  ∀ i, ∀ h : i < bs.length, s (start+i) % 256 = bs[i].val

theorem provided_little {s : Store} {start : Nat} {bs : Bytes}
    (stored : provided s start bs) :
    little s start bs.length = decode bs.reverse := by
  induction bs generalizing start with
  | nil => rfl
  | cons b bs ih =>
    have head : s start % 256 = b.val := by simpa using stored 0 (by simp)
    have tail : provided s (start+1) bs := by
      intro i h
      rw [show start+1+i=start+(i+1) by omega]
      exact stored (i+1) (by simpa using h)
    rw [List.reverse_cons,decode_append,List.length_cons,little,head,ih tail,Nat.add_comm]

def quotients (U B : Nat) (base : List Nat) (bs : Bytes) : Bytes :=
  let q := fun xs => (popBytes U B base xs).1
  q (q (q bs))

theorem pop_three {U B b : Nat} {base : List Nat}
    (ctx : Base U B base) (val : number B base = b) (bs : Bytes) :
    quotients U B base bs = encode bs.length (decode bs / b^3) := by
  have one : decode bs / b < 256^bs.length :=
    Nat.lt_of_le_of_lt (Nat.div_le_self _ _) (decode_bound bs)
  have two : decode bs / b / b < 256^bs.length :=
    Nat.lt_of_le_of_lt (Nat.div_le_self _ _) one
  simp only [quotients,full_pop ctx,val,length_encode,decode_encode _ _ one,
             decode_encode _ _ two]
  rw [Nat.div_div_eq_div_mul,Nat.div_div_eq_div_mul,show b^3=b*b*b by
    rw [Nat.pow_succ,Nat.pow_two], Nat.mul_assoc b b b]

def radixReady (U B cap : Nat) (a : Image) :=
  Width U B cap ∧ Dimensions a.cfg.half a.cfg.pk a.cfg.m a.cfg.ct a.cfg.salt

def sourceBase (B cap : Nat) (a : Image) :=
  limbs B cap a.cfg.half

structure PacketLoad where
  index : Nat
  pc : Nat
  len : Nat

def packetOK (start : Nat) (rows : List Fetch) (d : PacketLoad) :=
  match rows[d.index]? with
  | none => false
  | some r => decide (r.pc = d.pc ∧ r.part.lo = start ∧ r.part.hi = start+d.len ∧
                      start ≤ r.first ∧ r.last + r.width ≤ start+d.len ∧
                      (r.width = 16 ∨ r.width = 1))

def PacketAgreement (U B cap : Nat) (images : List Image) (f : Layout)
    (rows : List Fetch) (dir : List PacketLoad) :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
  ∀ a ∈ images, d.len = a.cfg.ct →
  ∀ input : Bytes, input.length = a.cfg.ct →
  ∀ off, r.first ≤ off → off ≤ r.last →
  ∀ s : Store, provided s f.zone.lo (quotients U B (sourceBase B cap a) input) →
  ∀ ws : List (Span × Store), (∀ v ∈ ws, allowedWrite f ⟨f.zone,0⟩ v.1) →
    little (applyStores ws s) off r.width =
      extract (decode (encode a.cfg.ct (decode input / a.cfg.half^3)).reverse)
        (off-f.zone.lo) r.width

theorem packet_agreement {U B cap : Nat} {images : List Image} {f : Layout}
    {rows : List Fetch} {dir : List PacketLoad}
    (ready : ∀ a ∈ images, radixReady U B cap a)
    (pass : ProtectedLayout f)
    (zone : (⟨f.zone,0⟩ : Fixed) ∈ f.cells ∧ f.zone.lo+498 ≤ f.zone.hi)
    (ok : dir.all (packetOK f.zone.lo rows) = true) :
    PacketAgreement U B cap images f rows dir := by
  intro d mem
  have ref := List.all_eq_true.mp ok d mem
  unfold packetOK at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro a chosen profile input size off low high s stored ws valid
    obtain ⟨w,dims⟩ := ready a chosen
    obtain ⟨ctx,value⟩ := concrete_base w dims
    rw [sourceBase,pop_three ctx value,size] at stored
    have readout := provided_little stored
    rw [length_encode] at readout
    have len : a.cfg.ct ≤ 498 := by unfold Dimensions at dims; omega
    have kept := read_preserved pass zone.1 valid s (Nat.le_refl f.zone.lo)
      (n:=a.cfg.ct) (by change f.zone.lo + a.cfg.ct ≤ f.zone.hi; omega)
    have fits : off-f.zone.lo+r.width ≤ a.cfg.ct := by omega
    rw [← readout,← kept,read_part fits,show f.zone.lo+(off-f.zone.lo)=off by omega]

def DrawAgreement (images : List Image) (start : Nat) (rows : List Fetch)
    (d : Selection) :=
  ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧ r.first = start ∧
  ∀ a ∈ images, ∀ s : Store,
    provided s start (drawBound a.cfg.pk a.cfg.m a.cfg.half) →
    little s r.first r.width =
      decode (encode a.cfg.m (a.cfg.half*a.cfg.half)).reverse % 256

theorem draw_agreement {U B cap : Nat} {images : List Image}
    {start : Nat} {rows : List Fetch} {d : Selection}
    (ready : ∀ a ∈ images, radixReady U B cap a)
    (ok : (match rows[d.index]? with
        | some r => decide (r.pc = d.pc ∧ r.first = start ∧ r.last = start ∧ r.width = 1)
        | none => false) = true) :
    DrawAgreement images start rows d := by
  unfold DrawAgreement
  cases h : rows[d.index]? with
  | none => simp [h] at ok
  | some r =>
    simp only [h,decide_eq_true_eq] at ok
    refine ⟨r,rfl,ok.1,ok.2.1,?_⟩
    intro a chosen s stored
    have dims := (ready a chosen).2
    unfold Dimensions at dims
    obtain ⟨pos,size,_,_,_,fit,_,_,_,capFits,_⟩ := dims
    rw [(square_bound fit size pos capFits).1] at stored
    have whole := provided_little stored
    rw [length_encode] at whole
    have fits : 0+1 ≤ a.cfg.m := by omega
    have part := read_part fits s start
    rw [whole,Nat.add_zero,extract,Nat.pow_zero,Nat.div_one,Nat.pow_one] at part
    rw [ok.2.1,ok.2.2.2,part]

#print axioms provided_little
#print axioms pop_three
#print axioms packet_agreement
#print axioms draw_agreement
end Chord.C90.Trace.Reads
