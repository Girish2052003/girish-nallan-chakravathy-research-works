import ScanRepresentatives
import Primality

/-! Composition with the earlier validator and field certificates. -/
namespace Chord.Affine
open Chord.Validation Chord.Certificates

variable {qs : List ℕ}

theorem shape (cert : Ready qs) : modulus qs % 4 = 3 := by
  have large := cert.2.1
  unfold modulus at large ⊢
  omega

/-- All scans use the representative function obtained from the two
    affine charts. Group charts, the discriminant test and Hasse's bound
    remain explicit mathematical premises. -/
def Statement (qs : List ℕ) [Fact (modulus qs).Prime] : Prop :=
  ∀ {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
    [DecidableEq G] [DecidableEq T] {A : ZMod (modulus qs)}
    (C : Chart A 1 G) (W : Chart A (-1) T), Admissible A →
    Gap (Fintype.card G) (modulus qs+1) * Gap (Fintype.card G) (modulus qs+1)
        ≤ 4*modulus qs →
    (∀ n, 2 ≤ n → n < modulus qs →
      let pt := pair C W n
      (pt.1 ≠ 0 ∧ C.coord pt.1 = n ∧ pt.2 = 0) ∨
        (pt.1 = 0 ∧ pt.2 ≠ 0 ∧ W.coord pt.2 = n)) ∧
    (Fintype.card G + Fintype.card T = 2*(modulus qs+1)) ∧
    (accepts (modulus qs) qs (representatives (modulus qs) (pair C W)) = true ↔
      Fintype.card G = modulus qs+1 ∧ Fintype.card T = modulus qs+1)

theorem using_charts [Fact (modulus qs).Prime] (cert : Ready qs) : Statement qs := by
  intro G T _ _ _ _ _ _ A C W disc hasse
  have h := shape cert
  have sum := group_sum C W h
  exact ⟨scan_entry C W h disc,sum,
    profile_order cert sum hasse (curve_geometry C W h)⟩

structure Verified (qs : List ℕ) : Prop where
  prime : (modulus qs).Prime
  numeric : Ready qs
  result : letI : Fact (modulus qs).Prime := ⟨prime⟩
           Statement qs

theorem verify (prime : (modulus qs).Prime) (cert : Ready qs) : Verified qs := by
  haveI : Fact (modulus qs).Prime := ⟨prime⟩
  exact ⟨prime,cert,using_charts cert⟩

theorem profile128 : Verified factors128 := verify Chord.Primality.p128 ready.1
theorem profile192 : Verified factors192 := verify Chord.Primality.p192 ready.2.1
theorem profile256 : Verified factors256 := verify Chord.Primality.p256 ready.2.2

#print axioms shape
#print axioms using_charts
#print axioms verify
#print axioms profile128
#print axioms profile192
#print axioms profile256
end Chord.Affine
