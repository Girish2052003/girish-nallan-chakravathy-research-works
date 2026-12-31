import PrivateLadder

/-! Masked commitments. A skipped slot keeps the stripped carriers, not
    their pre-ladder values. The availability bit is a ghost observation. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords Chord.C90.Schedule
open Chord.Projective (Frame Visit readyBit)
open Chord.ActionLinks.Source (Triple)

variable {h : ℕ} {c : FieldCtx h} {e : ℤ}

def avail (c : FieldCtx h) (A : Stage) :=
  !(zero c A.kernel.2) && !(zero c A.kernel.1) && !(zero c A.candidate.f.2)

theorem used_eq (c : FieldCtx h) (A : Stage) (e : ℤ) :
    Source.used c e A.kernel A.candidate.f = decide (e ≠ 0 ∧ avail c A) := by
  simp [Source.used,avail,Bool.and_assoc]

def writeFrame (c : FieldCtx h) (F : Point) (A : Stage) (b : Bool) : Triple :=
  ⟨Source.chooseCurve c F A.candidate.f b,
   Source.chooseImage c A.left A.candidate.left b,
   Source.chooseImage c A.right A.candidate.right b⟩

def writeExp (c : FieldCtx h) (e : ℤ) (b : Bool) : ℤ :=
  e - (b.toNat : ℤ) * (1 - 2*negBit c e)

theorem write_exact (u : ULong c) (A : Stage) (e : ℤ) :
    writeExp c e (Source.used c e A.kernel A.candidate.f) = e - delta e (avail c A) := by
  rw [writeExp,used_eq,sign_cast u,delta]
  split
  next ok => rw [decide_eq_true ok]; simp
  next no => rw [decide_eq_false no]; simp

theorem signed_store (u : ULong c) (A : Stage) (lo : -8 ≤ e) (hi : e ≤ 7) :
    let b := Source.used c e A.kernel A.candidate.f
    (-8 : ℤ) ≤ writeExp c e b ∧ writeExp c e b ≤ 7 ∧
    (writeExp c e b).natAbs = e.natAbs - b.toNat := by
  have inv := remaining_bounds e lo hi (avail c A)
  simp only [write_exact u]
  rw [used_eq]
  rw [show (decide (e ≠ 0 ∧ avail c A)).toNat =
      (if e ≠ 0 ∧ avail c A then 1 else 0) by split <;> rename_i hh <;> simp [hh]]
  exact inv

variable [Fact (2*h+1).Prime] {s : Frame (R h)} {v : Visit} {A : Stage} {F : Point}

theorem avail_exact (m : Staged c A s v) : avail c A = readyBit s v := by
  have y := m.2.2.2.1
  simp only [avail,zero_exact m.1.2,zero_exact m.1.1,zero_exact y.2,
    readyBit,transformed,Projective.candidate,Projective.event]
  simp [Bool.and_assoc]

theorem frame_exact (u : ULong c) (m : Staged c A s v) (f : Encodes c F s.f) :
    Models c (writeFrame c F A (Source.used c v.e A.kernel A.candidate.f))
      (Projective.takeStep s v) := by
  rw [used_eq,avail_exact m]
  let b := decide (v.e ≠ 0 ∧ readyBit s v)
  have x := choose_exact u f m.2.2.2.1 b
  have l := choose_exact u m.2.1 m.2.2.2.2.1 b
  have r := choose_exact u m.2.2.1 m.2.2.2.2.2 b
  simp only [b,readyBit,decide_eq_true_eq] at x l r ⊢
  exact ⟨x,l,r⟩

structure Result where
  frame : Triple
  rem : ℤ
  ready : Bool

def commit (c : FieldCtx h) (F : Point) (pre : Stage) (e : ℤ) : Result :=
  let used := Source.used c e pre.kernel pre.candidate.f
  ⟨writeFrame c F pre used,writeExp c e used,avail c pre⟩

def slot (k : Constants c) (S : Triple) (xs : Digits) (ell : ℕ) (e : ℤ) :=
  commit c S.f (stage k S xs ell e) e

def Matches (c : FieldCtx h) (out : Result) (s : Frame (R h)) (j : Visit) :=
  Models c out.frame (Projective.takeStep s j) ∧
  out.rem = j.e - delta j.e (readyBit s j) ∧
  out.ready = readyBit s j ∧ -8 ≤ out.rem ∧ out.rem ≤ 7

theorem commit_exact (u : ULong c) (m : Staged c A s v) (f : Encodes c F s.f)
    (lo : -8 ≤ v.e) (hi : v.e ≤ 7) :
    Matches c (commit c F A v.e) s v := by
  have update := write_exact u A v.e
  rw [avail_exact m] at update
  have bounds := signed_store u A lo hi
  exact ⟨frame_exact u m f,update,avail_exact m,bounds.1,bounds.2.1⟩

theorem slot_exact {S : Triple} {xs : Digits} {a ell : ℕ}
    (k : Constants c) (u : ULong c) (m : Models c S s)
    (degree : ValidDegree c ell) (wk : Words c xs a) (pos : 0 < a)
    (lo : -8 ≤ e) (hi : e ≤ 7) :
    Matches c (slot k S xs ell e) s (visit a ell e) := by
  have pm := stage_exact k u m degree wk pos lo hi
  rw [slot]
  generalize stage k S xs ell e = A at pm ⊢
  exact commit_exact (v:=visit a ell e) (A:=A) (s:=s) (F:=S.f) u pm m.1 lo hi

#print axioms commit_exact
#print axioms used_eq
#print axioms write_exact
#print axioms signed_store
#print axioms avail_exact
#print axioms frame_exact
#print axioms slot_exact
end Chord.ActionLinks
