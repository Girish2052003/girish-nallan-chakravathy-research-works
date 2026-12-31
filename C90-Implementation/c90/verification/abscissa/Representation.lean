import TangentsSecants
import Alive

/-! Interpretation of arbitrary nonzero projective pairs. The
    coordinate of infinity is never read as an affine abscissa. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Projective
open scoped Classical

abbrev XP (p : ℕ) := Chord.Projective.Point (ZMod p)

variable {p : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {P Q : XP p} {g h : G}

def Rep (C : Chart A B G) (P : XP p) (g : G) : Prop :=
  alive P ∧ if g = 0 then P.2 = 0 else P.1 = (C.coord g : ZMod p) * P.2

theorem affine_or_infinity (C : Chart A B G) (g : G) :
    g = 0 ∨ ∃ (x : ZMod p) (u : Root B (rhs A x)), g = C.finite x u := by
  obtain ⟨pt,rfl⟩ := C.ofPoint.surjective g
  rcases pt with _|⟨x,u⟩
  · exact Or.inl C.infinity
  · exact Or.inr ⟨x,u,rfl⟩

theorem rep_infinity : Rep C P 0 ↔ P.1 ≠ 0 ∧ P.2 = 0 := by
  rw [Rep,if_pos rfl]
  exact ⟨fun h => ⟨h.1.resolve_right (not_not.mpr h.2),h.2⟩,fun h => ⟨Or.inl h.1,h.2⟩⟩

theorem rep_finite (x : ZMod p) (u : Root B (rhs A x)) :
    Rep C P (C.finite x u) ↔ P.2 ≠ 0 ∧ P.1 = x*P.2 := by
  rw [Rep,if_neg (C.nonidentity _ _),C.coord_finite,ZMod.natCast_zmod_val]
  constructor
  · rintro ⟨ok,e⟩
    refine ⟨fun z => ?_,e⟩
    rw [z,mul_zero] at e
    exact ok.elim (fun f => f e) (fun f => f z)
  · exact fun h => ⟨Or.inr h.1,h.2⟩

theorem unit_infinity (C : Chart A B G) : Rep C (1,0) 0 :=
  rep_infinity.mpr ⟨one_ne_zero,rfl⟩

theorem unit_affine (C : Chart A B G) (x : ZMod p) (u : Root B (rhs A x)) :
    Rep C (x,1) (C.finite x u) :=
  (rep_finite x u).mpr ⟨one_ne_zero,(mul_one x).symm⟩

namespace Rep
variable (hP : Rep C P g) (hQ : Rep C Q g)

include hP in
theorem valid : alive P := hP.1

include hP in
theorem z_zero : P.2 = 0 ↔ g = 0 := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · rw [e] at hP ⊢
    exact iff_of_true (rep_infinity.mp hP).2 rfl
  · rw [e] at hP ⊢
    exact iff_of_false ((rep_finite _ _).mp hP).1 (C.nonidentity x u)

include hP in
theorem neg : Rep C P (-g) := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · rw [e,neg_zero]
    exact e ▸ hP
  · rw [e] at hP ⊢
    have inv : C.finite x (opposite u) = -C.finite x u := C.inversion x u
    rw [← inv,rep_finite]
    exact (rep_finite _ _).mp hP

include hP hQ in
theorem cross : P.1*Q.2 = P.2*Q.1 := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · rw [hP.z_zero.mpr e,hQ.z_zero.mpr e,mul_zero,zero_mul]
  · rw [e,rep_finite] at hP hQ
    rw [hP.2,hQ.2]
    ring

include hP hQ in
theorem x_zero_of (zero : P.1 = 0) : Q.1 = 0 := by
  have nz := hP.valid.resolve_left (not_not.mpr zero)
  have e := hP.cross hQ
  rw [zero,zero_mul] at e
  exact (mul_eq_zero.mp e.symm).resolve_left nz

include hP in
theorem killed_by_two (co : B ≠ 0) (zero : P.1 = 0) : (2:ℕ) • g = 0 := by
  rcases affine_or_infinity C g with e|⟨x,u,e⟩
  · rw [e,smul_zero]
  · rw [e,rep_finite] at hP
    rw [e]
    exact C.double_zero_x co x u ((mul_eq_zero.mp (hP.2.symm.trans zero)).resolve_right hP.1)

end Rep

theorem fixed_iff (co : B ≠ 0) (hP : Rep C P g) :
    Rep C P h ↔ h = g ∨ h = -g := by
  constructor
  · intro hQ
    rcases affine_or_infinity C g with e|⟨x,u,e⟩
    · exact Or.inl ((hQ.z_zero.mp (hP.z_zero.mpr e)).trans e.symm)
    · rw [e,rep_finite] at hP
      rcases affine_or_infinity C h with f|⟨y,v,f⟩
      · exact (hP.1 (hQ.z_zero.mpr f)).elim
      · rw [f,rep_finite] at hQ
        have eq : x = y := mul_right_cancel₀ hP.1 (hP.2.symm.trans hQ.2)
        subst y
        rw [e,f]
        exact C.same_abscissa co x u v
  · rintro (rfl|rfl)
    · exact hP
    · exact hP.neg

#print axioms affine_or_infinity
#print axioms rep_infinity
#print axioms rep_finite
#print axioms unit_infinity
#print axioms unit_affine
namespace Rep
#print axioms valid
#print axioms z_zero
#print axioms neg
#print axioms cross
#print axioms x_zero_of
#print axioms killed_by_two
end Rep
#print axioms fixed_iff
end Chord.Abscissa
