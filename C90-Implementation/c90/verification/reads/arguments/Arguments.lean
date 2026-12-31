import SpillLayout

/-! Composition of the constant-size object contracts for direct
internal calls. A zero width marks an argument outside this theorem. -/
namespace Chord.C90.Trace.Arguments

abbrev Forms := Nat → List Nat
abbrev Args := Nat → Nat
abbrev Available := Nat → Prop

structure Passed where
  index : Nat
  owner : Option Nat
  part : Span
  first : Nat
  last : Nat

structure Site where
  source : Nat
  pc : Nat
  target : Nat
  frame : Span
  params : List Passed

def width (forms : Forms) (fn k : Nat) :=
  ((forms fn)[k]?).getD 0

def area (forms : Forms) (c : Site) (p : Passed) : Span :=
  match p.owner with
  | none => c.frame
  | some i => ⟨0,width forms c.source i⟩

def good (forms : Forms) (c : Site) (p : Passed) :=
  let n := width forms c.target p.index
  let a := area forms c p
  decide (0 < n ∧ a.lo ≤ p.part.lo ∧ p.part.lo ≤ p.first ∧
          p.first ≤ p.last ∧ p.last+n ≤ p.part.hi ∧ p.part.hi ≤ a.hi)

def siteOK (forms : Forms) (c : Site) :=
  c.params.all (good forms c) &&
    (List.range (forms c.target).length).all (fun k =>
      decide (width forms c.target k = 0) || c.params.any (fun p => decide (p.index = k)))

def Live (forms : Forms) (available : Available) (fn : Nat) (args : Args) :=
  ∀ k j, j < width forms fn k → available (args k+j) ∧ args k+j < 2^64

def FrameLive (available : Available) (stack : Nat) (frame : Span) :=
  ∀ j, Inside frame j → available (stack+j) ∧ stack+j < 2^64

def origin (old : Args) (stack : Nat) (p : Passed) :=
  match p.owner with
  | none => stack
  | some i => old i

def Delivered (c : Site) (old fresh : Args) (stack : Nat) :=
  ∀ p ∈ c.params, ∃ d, p.first ≤ d ∧ d ≤ p.last ∧
    fresh p.index = (origin old stack p + d)%2^64

theorem positive {forms : Forms} {fn k : Nat} (nonzero : 0 < width forms fn k) :
    k < (forms fn).length := by
  by_cases h : k < (forms fn).length
  · exact h
  have fail := List.getElem?_eq_none (l:=forms fn) (i:=k) (by omega)
  simp [width,fail] at nonzero

def Safe (forms : Forms) (sites : List Site) :=
  ∀ c ∈ sites, ∀ available old fresh stack,
    Live forms available c.source old →
    FrameLive available stack c.frame →
    Delivered c old fresh stack →
    Live forms available c.target fresh

theorem establish {forms : Forms} {sites : List Site}
    (pass : sites.all (siteOK forms) = true) : Safe forms sites := by
  intro c mem available old fresh stack atEntry frame delivered k j inside
  have n : 0 < width forms c.target k := by omega
  have ref := List.all_eq_true.mp pass c mem
  simp only [siteOK,Bool.and_eq_true,List.all_eq_true,Bool.or_eq_true,decide_eq_true_eq,
    List.any_eq_true] at ref
  have hit := ref.2 k (List.mem_range.mpr (positive n))
  obtain ⟨p,hp,rfl⟩ := hit.resolve_left (by omega)
  have size := ref.1 p hp
  simp only [good,decide_eq_true_eq] at size
  obtain ⟨d,lo,hi,reaches⟩ := delivered p hp
  have room : Inside (area forms c p) (d+j) := by unfold Inside; omega
  have safe : available (origin old stack p + (d+j)) ∧ origin old stack p + (d+j) < 2^64 := by
    cases t : p.owner with
    | none =>
      simp only [origin,area,t] at room ⊢
      exact frame _ room
    | some i =>
      simp only [origin,area,t,Inside] at room ⊢
      exact atEntry i _ room.2
  rw [reaches,Nat.mod_eq_of_lt (by omega),Nat.add_assoc]
  exact safe

/-- Arbitrary nesting along certified calls, under the persistence
of the assumed validity predicate at each level. -/
inductive Activation (sites : List Site) (available : Available)
    (entry : Nat) (initial : Args) : Nat → Args → Prop where
  | root : Activation sites available entry initial entry initial
  | child {c : Site} {args next : Args} {stack : Nat}
      (previous : Activation sites available entry initial c.source args)
      (call : c ∈ sites) (frame : FrameLive available stack c.frame)
      (sent : Delivered c args next stack) :
      Activation sites available entry initial c.target next

theorem nested {sites : List Site} {available : Available}
    {entry fn : Nat} {initial args : Args} {forms : Forms}
    (sitesOK : Safe forms sites) (start : Live forms available entry initial)
    (reach : Activation sites available entry initial fn args) :
    Live forms available fn args := by
  induction reach with
  | root => exact start
  | child previous call frame sent ih => exact sitesOK _ call _ _ _ _ ih frame sent

structure Use where
  fn : Nat
  pc : Nat
  index : Nat
  first : Nat
  last : Nat
  bytes : Nat

def used (forms : Forms) (u : Use) :=
  decide (u.first ≤ u.last ∧ 0 < u.bytes ∧ u.last+u.bytes ≤ width forms u.fn u.index)

def ValidReads (forms : Forms) (sites : List Site) (uses : List Use) :=
  ∀ u ∈ uses, ∀ available entry initial args,
      Live forms available entry initial →
      Activation sites available entry initial u.fn args →
      ∀ off, u.first ≤ off → off ≤ u.last →
      ∀ b, b < u.bytes →
        available (args u.index + off + b) ∧
        (args u.index + off + b)%2^64 = args u.index + off + b

theorem admitted {forms : Forms} {sites : List Site} {uses : List Use}
    (sitesOK : Safe forms sites) (pass : uses.all (used forms) = true) :
    ValidReads forms sites uses := by
  intro u mem available entry initial args originOK reach off lo hi b inside
  have fit := List.all_eq_true.mp pass u mem
  simp only [used,decide_eq_true_eq] at fit
  have live := nested sitesOK originOK reach u.index (off+b) (by omega)
  rw [Nat.add_assoc]
  exact ⟨live.1,Nat.mod_eq_of_lt live.2⟩

#print axioms positive
#print axioms establish
#print axioms nested
#print axioms admitted
end Chord.C90.Trace.Arguments
