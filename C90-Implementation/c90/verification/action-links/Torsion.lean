import SlotGeometry

/-! Local order invariant for the two carrier registers. Existence lets
    the groups and charts change when a quotient is committed. -/
namespace Chord.ActionLinks.Geometry
open Chord.Abscissa Chord.Projective
open Chord.Affine (Chart)
variable {h ell a k : ℕ} [Fact (2*h+1).Prime] {A : R h}
variable {F P Q : XP (2*h+1)} {s : Frame (R h)} {e : ℤ}

def Torsion (F P : XP (2*h+1)) (k : ℕ) : Prop :=
  ∃ (G : Type) (_ : AddCommGroup G) (A B : R h) (C : Chart A B G) (g : G),
    Parameters C F.1 F.2 ∧ Rep C P g ∧ k • g = 0

def Bound (s : Frame (R h)) (k : ℕ) :=
  good s ∧ Torsion s.f s.left k ∧ Torsion s.f s.right k

namespace Torsion
theorem alive (t : Torsion F P k) : Projective.alive P := by
  obtain ⟨_,_,_,_,_,_,_,pt,_⟩ := t
  exact pt.1

theorem shrink (t : Torsion F P (k*a)) (pos : 0 < k) :
    Torsion F (evaluate F.1 F.2 P k) a := by
  obtain ⟨G,inst,A,B,C,g,cfg,pt,kill⟩ := t
  rw [mul_nsmul] at kill
  exact ⟨G,inst,A,B,C,k • g,cfg,(evaluate_rep cfg pt pos).2,kill⟩

#print axioms alive
#print axioms shrink
end Torsion

/-- Only the image of this point is requested. The map can change
    with the point, source chart and selected kernel. -/
def Mapped (F F' P Q : XP (2*h+1)) : Prop :=
  ∀ (G : Type) [AddCommGroup G] (A B : R h) (C : Chart A B G) (g : G),
    Parameters C F.1 F.2 → Rep C P g →
      ∃ (H : Type) (_ : AddCommGroup H) (A' B' : R h) (E : Chart A' B' H) (f : G →+ H),
        Parameters E F'.1 F'.2 ∧ Rep E Q (f g)

namespace Torsion
theorem transport {F' : XP (2*h+1)} (t : Torsion F P k) (map : Mapped F F' P Q) :
    Torsion F' Q k := by
  obtain ⟨G,inst,A,B,C,g,cfg,pt,kill⟩ := t
  obtain ⟨H,j,A',B',E,f,cfg',pt'⟩ := map G A B C g cfg pt
  exact ⟨H,j,A',B',E,f g,cfg',pt',by rw [← map_nsmul,kill,map_zero]⟩

#print axioms transport
end Torsion

variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T}

theorem order_lift [Fintype G] [Fintype T] (setup : Setup C W F.1 F.2)
    (curve : Fintype.card G = 2*h+1+1) (twist : Fintype.card T = 2*h+1+1)
    (live : alive P) : Torsion F P (2*h+1+1) := by
  have left (x : G) (rep : Rep C P x) : Torsion F P (2*h+1+1) :=
    ⟨G,_,A,1,C,x,setup.left,rep,by rw [← curve]; exact card_nsmul_eq_zero⟩
  have right (x : T) (rep : Rep W P x) : Torsion F P (2*h+1+1) :=
    ⟨T,_,A,-1,W,x,setup.right,rep,by rw [← twist]; exact card_nsmul_eq_zero⟩
  by_cases z : P.2 = 0
  · exact left 0 (rep_infinity.mpr ⟨live.resolve_right (not_not.mpr z),z⟩)
  · let x := P.1/P.2
    have eq : P.1 = x*P.2 := (div_mul_cancel₀ _ z).symm
    rcases Affine.cover setup.shape (Affine.rhs A x) with ⟨⟨y⟩⟩|⟨⟨y⟩⟩
    · exact left _ ((rep_finite x y).mpr ⟨z,eq⟩)
    · exact right _ ((rep_finite x y).mpr ⟨z,eq⟩)

theorem cofactor_bound [Fintype G] [Fintype T] (setup : Setup C W s.f.1 s.f.2)
    (curve : Fintype.card G = 2*h+1+1) (twist : Fintype.card T = 2*h+1+1)
    (ok : good s) (factor : 2*h+1+1 = a*k) :
    Bound (Projective.prepare s (Words.tail k) (parity k)) a := by
  have prepare (P : XP (2*h+1)) (live : alive P) :
      Torsion s.f (evaluate s.f.1 s.f.2 P k) a := by
    have mult : Torsion s.f P (k*a) := by
      rw [Nat.mul_comm,← factor]
      exact order_lift setup curve twist live
    exact mult.shrink (Nat.pos_of_ne_zero (fun eq => by rw [eq,mul_zero] at factor; omega))
  have l := prepare _ ok.2.1
  have r := prepare _ ok.2.2
  exact ⟨⟨ok.1,l.alive,r.alive⟩,l,r⟩

namespace Bound
theorem selected (ok : Bound s k) (e : ℤ) :
    Torsion s.f (selectedCarrier s e) k := by
  unfold selectedCarrier
  split
  · exact ok.2.2
  · exact ok.2.1

#print axioms selected
end Bound

theorem strip_shrinks (t : Torsion s.f P (ell*a)) (odd : ell%2 = 1) (e : ℤ) :
    Torsion s.f (strip s (visit a ell e) P).1 a := by
  have pos : 0 < ell := by omega
  have scaled := t.shrink pos
  rw [evaluate,parity,decide_eq_true odd] at scaled
  exact scaled

#print axioms order_lift
#print axioms cofactor_bound
#print axioms strip_shrinks
end Chord.ActionLinks.Geometry
