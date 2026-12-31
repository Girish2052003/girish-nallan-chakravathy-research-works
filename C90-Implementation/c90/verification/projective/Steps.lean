import Transport
namespace Chord.Projective
open Chord.Carriers Chord.Extracted

variable {K : Type} [Field K]

/-- The order of cur in quotient, starting with the kernel. -/
def more (F B prev cur : Point K) : ℕ → List (Point K)
  | 0 => []
  | k+1 => cur :: more F B cur (addDiff prev cur B) k

def kernelList (F B : Point K) (l : ℕ) :=
  match (l-1)/2 with
  | 0 => []
  | k+1 => B :: more F B B (dbl F.1 F.2 B) k

structure Frame (K : Type) where
  f : Point K
  left : Point K
  right : Point K

structure Visit where
  tail : List Bool
  odd : Bool
  ellBits : List Bool
  ell : ℕ
  e : ℤ

/-- Scalar tails after the leading one. The degree is odd. -/
def kernel (s : Frame K) (v : Visit) [DecidableEq K] :=
  multiple s.f.1 s.f.2 (if v.e < 0 then s.right else s.left) v.tail v.odd

def strip (s : Frame K) (v : Visit) (B : Point K) [DecidableEq K] :=
  multiple s.f.1 s.f.2 B v.ellBits true

def event (B : Point K) (v : Visit) (ps : List (Point K)) : Event K :=
  ⟨B, v.e, v.ell, minusProd ps, plusProd ps⟩

def takeStep [DecidableEq K] (s : Frame K) (v : Visit) :=
  let B := (kernel s v).1
  let ps := kernelList s.f B v.ell
  let ev := event B v ps
  let use := v.e ≠ 0 ∧ B.2 ≠ 0 ∧ B.1 ≠ 0 ∧ (candidate s.f ev).2 ≠ 0
  let act := fun P =>
    let T := (strip s v P).1
    if use then transport ps T else T
  Frame.mk (slot s.f ev) (act s.left) (act s.right)

def hypotheses (s : Frame K) (v : Visit) [DecidableEq K] :=
  (∃ j, v.ell = 2*j+1) ∧
  (v.e ≠ 0 → (kernel s v).1.2 ≠ 0 → (kernel s v).1.1 ≠ 0 →
    separated (kernelList s.f (kernel s v).1 v.ell))

def geometry [DecidableEq K] : Frame K → List Visit → Prop
  | _, [] => True
  | s, v::vs => hypotheses s v ∧ geometry (takeStep s v) vs

def flags [DecidableEq K] : Frame K → List Visit → Prop
  | _, [] => True
  | s, v::vs => (kernel s v).2 = true ∧ (strip s v s.left).2 = true ∧
      (strip s v s.right).2 = true ∧ flags (takeStep s v) vs

variable {p : ℕ} [Fact p.Prime]

def good (s : Frame (ZMod p)) := validFrame s.f ∧ alive s.left ∧ alive s.right

theorem calls_ok (m : p % 4 = 3) {s : Frame (ZMod p)} (ok : good s) (v : Visit) :
    (kernel s v).2 = true ∧ (strip s v s.left).2 = true ∧
    (strip s v s.right).2 = true := by
  have B : alive (if v.e < 0 then s.right else s.left) := by
    split
    · exact ok.2.2
    · exact ok.2.1
  exact ⟨(frame_multiple m ok.1 B v.tail v.odd).2,
         (frame_multiple m ok.1 ok.2.1 v.ellBits true).2,
         (frame_multiple m ok.1 ok.2.2 v.ellBits true).2⟩

theorem step_ok (m : p % 4 = 3) {s : Frame (ZMod p)} (ok : good s)
    (v : Visit) (contract : hypotheses s v) : good (takeStep s v) := by
  let B := (kernel s v).1
  let ps := kernelList s.f B v.ell
  let ev := event B v ps
  have valid : usable ev := by
    intro active finite present
    exact ⟨contract.1, factors_ne (contract.2 active finite present)⟩
  let use := v.e ≠ 0 ∧ B.2 ≠ 0 ∧ B.1 ≠ 0 ∧ (candidate s.f ev).2 ≠ 0
  have points (P : Point (ZMod p)) (hp : alive P) :
      alive (if use then transport ps (strip s v P).1 else (strip s v P).1) := by
    have pt := (frame_multiple m ok.1 hp v.ellBits true).1
    split
    · rename_i h
      exact transport_alive (two_ne m) (contract.2 h.1 h.2.1 h.2.2.1) pt
    · exact pt
  exact ⟨(slot_ok m ok.1 valid).1, points _ ok.2.1, points _ ok.2.2⟩

theorem walk_ok (m : p % 4 = 3) (s : Frame (ZMod p)) (ok : good s)
    (vs : List Visit) (contract : geometry s vs) :
    flags s vs ∧ good (vs.foldl takeStep s) := by
  induction vs generalizing s with
  | nil => exact ⟨trivial,ok⟩
  | cons v vs ih =>
    obtain ⟨hk,hl,hr⟩ := calls_ok m ok v
    obtain ⟨rest,last⟩ := ih _ (step_ok m ok v contract.1) contract.2
    exact ⟨⟨hk,hl,hr,rest⟩,last⟩

#print axioms calls_ok
#print axioms step_ok
#print axioms walk_ok
end Chord.Projective
