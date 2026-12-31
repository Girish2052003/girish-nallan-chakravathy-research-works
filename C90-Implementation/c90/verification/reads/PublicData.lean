import Setup

/-! Decode the public metadata prefix of snapshots and the SHAKE
rotation table. Values are natural numbers in little-endian order. -/
namespace Chord.C90.Trace.Reads
open Chord.C90.Trace.Ranges

structure Image where
  cfg : Setup
  header : Nat

structure Cell where
  start : Nat
  width : Nat
  value : Nat

def fields (s : Setup) : List Cell :=
  [⟨0,4,s.factors.length⟩,⟨528,4,s.words⟩,⟨532,4,s.tag⟩,⟨536,4,s.salt⟩,
   ⟨544,8,s.pk⟩,⟨552,8,s.sk⟩,⟨560,8,s.ct⟩,⟨568,8,s.m⟩]

def words (offset : Nat) : List Nat → List Cell
  | [] => []
  | v::vs => ⟨offset,4,v⟩ :: words (offset+4) vs

def extract (memory off width : Nat) : Nat :=
  memory / 256^off % 256^width

def matchesCell (memory length : Nat) (c : Cell) :=
  decide (c.start+c.width ≤ length ∧ extract memory c.start c.width = c.value)

def Decodes (memory length : Nat) (cells : List Cell) : Prop :=
  ∀ c ∈ cells, ∀ m : Nat, m % 256^length = memory →
      extract m c.start c.width = c.value

theorem extract_prefix {m off width n : Nat} (fits : off+width ≤ n) :
    extract (m % 256^n) off width = extract m off width := by
  have dvd := Nat.pow_dvd_pow 256 fits
  rw [Nat.pow_add] at dvd
  unfold extract
  rw [← Nat.mod_mul_right_div_self, Nat.mod_mod_of_dvd _ dvd,
      Nat.mod_mul_right_div_self]

theorem decode_cells {memory length : Nat} {cells : List Cell}
    (pass : cells.all (matchesCell memory length) = true) :
    Decodes memory length cells := by
  intro c mem m unchanged
  have h := List.all_eq_true.mp pass c mem
  simp only [matchesCell,decide_eq_true_eq] at h
  rw [← extract_prefix h.1,unchanged,h.2]

theorem word_member {xs : List Nat} (off i : Nat) (lt : i < xs.length) :
    (⟨off+4*i,4,xs[i]⟩ : Cell) ∈ words off xs := by
  induction xs generalizing off i with
  | nil => simp at lt
  | cons y ys ih =>
    cases i with
    | zero => simp [words]
    | succ i =>
      have small : i < ys.length := by simpa using lt
      rw [words,List.getElem_cons_succ, show off+4*(i+1) = off+4+4*i by omega]
      exact List.mem_cons_of_mem _ (ih _ _ small)

def imageOK (a : Image) :=
  decide (a.header < 256^576) &&
    (fields a.cfg ++ words 4 a.cfg.factors).all (matchesCell a.header 576)

def PublicMetadata (images : List Image) : Prop :=
  Fittings (images.map Image.cfg) ∧
  ∀ a ∈ images,
    a.header < 256^576 ∧
    Decodes a.header 576 (fields a.cfg) ∧
    ∀ m : Nat, m % 256^576 = a.header →
      ∀ i, ∀ h : i < a.cfg.factors.length, extract m (4+4*i) 4 = a.cfg.factors[i]

theorem public_metadata {images : List Image}
    (fit : (images.map Image.cfg).all matchesSetup = true)
    (pass : images.all imageOK = true) : PublicMetadata images := by
  refine ⟨fit_setup fit,?_⟩
  intro a mem
  have good := List.all_eq_true.mp pass a mem
  simp only [imageOK,Bool.and_eq_true,decide_eq_true_eq,List.all_append] at good
  refine ⟨good.1,decode_cells good.2.1,?_⟩
  intro m unchanged i h
  exact decode_cells good.2.2 _ (word_member 4 i h) m unchanged

def rho := [0,1,62,28,27,36,44,6,55,20,3,10,43,25,39,41,45,15,21,8,18,2,61,56,14]

def PublicRotations (table : Nat) : Prop :=
  table < 256^100 ∧ ∀ m : Nat, m % 256^100 = table →
  ∀ i, ∀ h : i < rho.length, extract m (4*i) 4 = rho[i] ∧ rho[i] < 64

theorem public_rotations {table : Nat} (fits : table < 256^100)
    (pass : (words 0 rho).all (matchesCell table 100) = true) :
    PublicRotations table := by
  refine ⟨fits,?_⟩
  intro m unchanged i h
  have known := decode_cells pass _ (word_member 0 i h) m unchanged
  have small : ∀ x ∈ rho, x < 64 := by decide +kernel
  exact ⟨by simpa using known, small _ (List.getElem_mem h)⟩

#print axioms extract_prefix
#print axioms decode_cells
#print axioms word_member
#print axioms public_metadata
#print axioms public_rotations

end Chord.C90.Trace.Reads
