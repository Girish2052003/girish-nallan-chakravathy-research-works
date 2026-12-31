import OrderLoop
import CertifiedScan

/-! Composition for the actual prime profiles. The projective test
    itself is independent of the groups and their point charts. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Validation Chord.Certificates Chord.Extracted

variable {p : ℕ} [Fact p.Prime] {A n d : ZMod p}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T} {qs : List ℕ}

/-- The exact projective parameter pair of the extracted start_curve
    expression, when expressed in its prime residue field. -/
theorem start_normalized {h : ℕ} [Fact (2*h+1).Prime] (a : R h)
    (two : (2 : R h) ≠ 0) : start_curve a = ((a+2)/4,1) := by
  apply Prod.ext
  · apply (eq_div_iff_mul_eq (Chord.Projective.four_ne two)).mpr
    rw [mul_comm,start_value]
    exact mul_one _
  · rfl

def check (n d : ZMod p) (qs : List ℕ) :=
  OrderLoop.loop n d qs (fun _ => false) ((abscissae p p 2).map (input p))

def validator (A : ZMod p) (qs : List ℕ) := check ((A+2)/4) 1 qs

theorem aligned (C : Chart A 1 G) (W : Chart A (-1) T)
    (shape : p%4 = 3) (disc : Admissible A) :
    List.Forall₂ (Lift C W) ((abscissae p p 2).map (input p))
      (representatives p (pair C W)) := by
  have large : 2 < p := by omega
  have all : ∀ i ∈ abscissae p p 2, 2 ≤ i ∧ i < p := by
    intro i mem
    rw [abscissae_exact p (by decide) large (by omega)] at mem
    obtain ⟨j,h,e⟩ := List.mem_range'.mp mem
    omega
  unfold representatives
  generalize abscissae p p 2 = ns at *
  induction ns with
  | nil => exact .nil
  | cons i ns ih =>
    have bounds := all i (List.mem_cons_self ..)
    exact .cons (input_lift C W shape disc i bounds.1 bounds.2)
      (ih (fun x hx => all x (List.mem_cons_of_mem _ hx)))

variable [Fintype G] [Fintype T]

theorem check_iff (cfg : Setup C W n d) (pr : PrimeList qs)
    (order : 4*qs.prod = p+1) (capacity : 4*p < qs.prod*qs.prod)
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p) :
    check n d qs = true ↔ Fintype.card G = p+1 ∧ Fintype.card T = p+1 := by
  classical
  have e := aligned C W cfg.shape cfg.disc
  have large : 2 < p := by have := cfg.shape; omega
  rw [check,OrderLoop.accepts_exact cfg pr order e]
  exact order_iff (Fact.out : p.Prime).pos pr order capacity (group_sum C W cfg.shape)
    hasse (from_geometry large (curve_geometry C W cfg.shape))

theorem validator_iff (arithmetic : p%4 = 3) (disc : Admissible A)
    (left : Secants C) (right : Secants W) (pr : PrimeList qs)
    (order : 4*qs.prod = p+1) (capacity : 4*p < qs.prod*qs.prod)
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p) :
    validator A qs = true ↔ Fintype.card G = p+1 ∧ Fintype.card T = p+1 :=
  check_iff (C := C) (W := W)
    ⟨arithmetic,disc,left,right,standard_ratio (two_ne arithmetic) A⟩ pr order capacity hasse

def Statement (qs : List ℕ) [Fact (modulus qs).Prime] : Prop :=
  ∀ {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
    {A : ZMod (modulus qs)} (C : Chart A 1 G) (W : Chart A (-1) T),
    Admissible A → Secants C → Secants W →
    Gap (Fintype.card G) (modulus qs+1) * Gap (Fintype.card G) (modulus qs+1)
      ≤ 4*modulus qs →
    (validator A qs = true ↔
      Fintype.card G = modulus qs+1 ∧ Fintype.card T = modulus qs+1)

structure Result (qs : List ℕ) : Prop where
  prime : (modulus qs).Prime
  numeric : Ready qs
  result : letI : Fact (modulus qs).Prime := ⟨prime⟩
           Statement qs

theorem instantiate (ready : Chord.Affine.Verified qs) : Result qs := by
  haveI : Fact (modulus qs).Prime := ⟨ready.prime⟩
  have facts := ready.numeric
  refine ⟨ready.prime,facts,?_⟩
  intro G T _ _ _ _ A C W disc left right hasse
  exact validator_iff (Chord.Affine.shape facts) disc left right
    facts.1 facts.2.2.1.1 facts.2.2.2 hasse

theorem profile128 : Result factors128 := instantiate Chord.Affine.profile128
theorem profile192 : Result factors192 := instantiate Chord.Affine.profile192
theorem profile256 : Result factors256 := instantiate Chord.Affine.profile256

#print axioms start_normalized
#print axioms aligned
#print axioms check_iff
#print axioms validator_iff
#print axioms instantiate
#print axioms profile128
#print axioms profile192
#print axioms profile256
end Chord.Abscissa
