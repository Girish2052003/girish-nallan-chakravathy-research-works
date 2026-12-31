import Branches

/-! Local value model for the seven forward compares in the inlined sampler.
    The matcher checks the actual threshold and immediate lists, fallthrough
    pair, all jump targets and the success tests in both library builds. -/
namespace Chord.C90.Trace
open Control Control.Sampling Binary

def ja (x y : Word) : Bool := !carry x y && !(x == y)

theorem ja_exact (x y : Word) : ja x y = true ↔ y.toNat < x.toNat := by
  have eq : x = y ↔ x.toNat = y.toNat :=
    ⟨fun h => congrArg BitVec.toNat h, BitVec.eq_of_toNat_eq⟩
  simp only [ja,Bool.and_eq_true,Bool.not_eq_true',Bool.eq_false_iff,
    ne_eq,carry_iff,beq_iff_eq,eq]
  omega

/-- SBB r9d,r9d with CMP's unsigned borrow followed by ADD r9d,1. -/
def bottom (x : Word) : Word :=
  x - x - (if carry x 1 then 1 else 0) + 1

theorem bottom_exact (x : Word) : (bottom x).toNat = topMask x.toNat 1 := by
  simp only [bottom,BitVec.sub_self,carry_iff]
  rw [topMask]
  have one : (1 : Word).toNat = 1 := rfl
  rw [one]
  split
  · rw [if_pos (by omega),topMask,if_neg (by omega)]
    rfl
  · rw [if_neg (by omega)]
    rfl

/-- The mask for a taken JA is 2 * threshold + 1. -/
def tailChoice (x : Word) : List Nat → List Bool × Word
  | [] => ([],bottom x)
  | t :: ts =>
    if ja x (BitVec.ofNat 32 t) then ([true], BitVec.ofNat 32 (2*t+1))
    else let rest := tailChoice x ts
         (false::rest.1,rest.2)

theorem forward_threshold (x : Word) (t : Nat) (ts : List Nat)
    (room : t < 128) (next : (tailChoice x ts).2.toNat = topMask x.toNat t) :
    (tailChoice x (t::ts)).2.toNat = topMask x.toNat (2*t+1) := by
  have hv : (BitVec.ofNat 32 t).toNat = t := by
    rw [BitVec.toNat_ofNat,Nat.mod_eq_of_lt (by omega)]
  have half : (2*t+1)/2=t := by omega
  rw [tailChoice,topMask,half]
  simp only [ja_exact,hv]
  split
  · rw [if_neg (by omega)]
    exact (BitVec.toNat_ofNat ..).trans (Nat.mod_eq_of_lt (by omega))
  · rw [if_pos (by omega)]
    exact next

def choice (x : Octet) := tailChoice (x.setWidth 32) [127,63,31,15,7,3,1]

theorem choice_exact (x : Octet) : (choice x).2.toNat = topMask x.toNat 255 := by
  have bound : x.toNat < 256 := x.isLt
  have ext : (x.setWidth 32).toNat = x.toNat := by
    rw [BitVec.toNat_setWidth,Nat.mod_eq_of_lt (by omega)]
  rw [choice,← ext]
  exact forward_threshold _ 127 _ (by decide)
    (forward_threshold _ 63 _ (by decide)
    (forward_threshold _ 31 _ (by decide)
    (forward_threshold _ 15 _ (by decide)
    (forward_threshold _ 7 _ (by decide)
    (forward_threshold _ 3 _ (by decide)
    (forward_threshold _ 1 _ (by decide) (bottom_exact _)))))))

theorem profile_trace {n : Nat} (a b : Bytes (n+1)) (base : Nat)
    (left : bigEndian a = base^2) (right : bigEndian b = base^2) :
    choice (a 0) = choice (b 0) := by
  rw [fixed_bytes a b (left.trans right.symm)]

/-- JE after TEST EAX,EAX. Only the zero/nonzero bit is public. -/
def providerJump (eax : Word) := (eax &&& eax == 0#32)

theorem provider_status (a b : Word) (status : a = 0 ↔ b = 0) :
    providerJump a = providerJump b := by
  apply Bool.eq_iff_iff.mpr
  simpa [providerJump] using status

#print axioms ja_exact
#print axioms bottom_exact
#print axioms forward_threshold
#print axioms choice_exact
#print axioms profile_trace
#print axioms provider_status
end Chord.C90.Trace
