import ActionVisits

/-! Discharge the separated-list hypothesis for actual odd-order kernels.
    The affine charts, tangent and secant rules are explicit parameters. -/
namespace Chord.ActionLinks.Geometry
open Chord.Abscissa Chord.Projective
open Chord.Affine (Chart)
variable {p ell i j : ℕ} [Fact p.Prime] {A B : ZMod p}
variable {G : Type} [AddCommGroup G] {C : Chart A B G} {P Q F D : XP p} {g x y : G}

theorem point_exists (C : Chart A B G) (x : G) : ∃ P, Rep C P x := by
  rcases affine_or_infinity C x with rfl|⟨a,b,rfl⟩
  · exact ⟨_,unit_infinity C⟩
  · exact ⟨_,unit_affine C a b⟩

theorem odd_two (odd : ell%2 = 1) (killed : ell • x = 0)
    (dbl : (2:ℕ) • x = 0) : x = 0 := by
  rw [reduce_parity _ dbl,odd,one_nsmul] at killed
  exact killed

theorem both (co : B ≠ 0) (odd : ell%2 = 1) (killed : ell • x = 0)
    (nz : x ≠ 0) (rep : Rep C P x) : P.1 ≠ 0 ∧ P.2 ≠ 0 :=
  ⟨fun z => nz (odd_two odd killed (rep.killed_by_two co z)),mt rep.z_zero.mp nz⟩

theorem no_reciprocal (setup : Parameters C F.1 F.2) (odd : ell%2 = 1)
    (kx : ell • x = 0) (ky : ell • y = 0) (nz : x+y ≠ 0)
    (left : Rep C P x) (right : Rep C Q y) : P.1*Q.1 ≠ P.2*Q.2 := by
  intro reciprocal
  have kill : ell • (x+y) = 0 := by rw [smul_add,kx,ky,add_zero]
  apply nz
  apply odd_two odd kill
  by_cases same : x=y
  · subst y
    have nonzero : x ≠ 0 := fun h => nz (by rw [h,add_zero])
    have qz := (both setup.co odd kx nonzero right).2
    have cross := left.cross right
    have sq : P.1^2=P.2^2 := by
      apply mul_right_cancel₀ qz
      calc
        _ = P.1*(P.1*Q.2) := by ring
        _ = P.2*(P.1*Q.1) := by rw [cross]; ring
        _ = _ := by rw [reciprocal]; ring
    rw [← two_nsmul]
    apply (doubling setup.two setup.curve setup.co setup.constants left).killed_by_two setup.co
    rw [dbl,Extracted.twice_value _ _ _ _ _ setup.constants.2]
    simp [sq]
  · obtain ⟨T,rep⟩ := point_exists C (x-y)
    have killed : ell • (x-y) = 0 := by rw [smul_sub,kx,ky,sub_self]
    have hn := both setup.co odd killed (sub_ne_zero.mpr same) rep
    have sum := differential_correct setup.two setup.curve setup.co setup.law hn.1 hn.2
      rep left right
    apply sum.killed_by_two setup.co
    rw [addDiff,Extracted.differential_value]
    simp [reciprocal]

theorem mul_kill (killed : ell • g = 0) (i : ℕ) : ell • (i • g) = 0 := by
  rw [← mul_nsmul,Nat.mul_comm, mul_nsmul,killed,smul_zero]

theorem mul_nz (order : addOrderOf g = ell) (pos : 0 < i) (small : i < ell) :
    i • g ≠ 0 := by
  intro z
  have dv := addOrderOf_dvd_iff_nsmul_eq_zero.mpr z
  rw [order] at dv
  exact (not_le_of_gt small) (Nat.le_of_dvd pos dv)

def Half (C : Chart A B G) (ell : ℕ) (g : G) (P : XP p) :=
  ∃ i : ℕ, 0 < i ∧ i ≤ (ell-1)/2 ∧ Rep C P (i • g)

theorem tail_represented (setup : Parameters C F.1 F.2) (odd : ell%2 = 1)
    (killed : ell • g = 0) (order : addOrderOf g = ell) (base : Rep C D g)
    (prev : Rep C P (i • g)) (cur : Rep C Q ((i+1) • g)) (pos : 0 < i)
    (small : i+j ≤ (ell-1)/2) :
    ∀ T ∈ more F D P Q j, Half C ell g T := by
  induction j generalizing i P Q with
  | zero => simp [more]
  | succ j ih =>
    rw [more,List.forall_mem_cons]
    refine ⟨⟨i+1,by omega,by omega,cur⟩,?_⟩
    have hn := both setup.co odd (mul_kill killed i) (mul_nz order pos (by omega)) prev
    have diff : Rep C P (((i+1) • g) - g) := by
      rw [add_nsmul,one_nsmul,add_sub_cancel_right]
      exact prev
    have next := differential_correct setup.two setup.curve setup.co setup.law hn.1 hn.2
      diff cur base
    have out : Rep C (addDiff P Q D) ((i+1+1) • g) := by
      rw [add_nsmul,one_nsmul]
      exact next
    exact ih cur out (by omega) (by omega)

theorem list_represented (setup : Parameters C F.1 F.2) (odd : ell%2 = 1)
    (killed : ell • g = 0) (order : addOrderOf g = ell) (base : Rep C D g) :
    ∀ T ∈ kernelList F D ell, Half C ell g T := by
  rw [kernelList]
  cases e : (ell-1)/2 with
  | zero => simp
  | succ j =>
    have first : Rep C D ((1:ℕ) • g) := by rw [one_nsmul]; exact base
    have db := doubling setup.two setup.curve setup.co setup.constants base
    simp only [List.forall_mem_cons]
    exact ⟨⟨1,by decide,by omega,first⟩,
      tail_represented setup odd killed order base first db (by decide) (by omega)⟩

theorem kernel_separated (setup : Parameters C F.1 F.2) (odd : ell%2 = 1)
    (killed : ell • g = 0) (order : addOrderOf g = ell) (base : Rep C D g) :
    separated (kernelList F D ell) := by
  have list := list_represented setup odd killed order base
  constructor
  · intro P hp
    obtain ⟨i,lo,hi,rep⟩ := list P hp
    exact both setup.co odd (mul_kill killed i) (mul_nz order lo (by omega)) rep
  · intro P hp Q hq
    obtain ⟨i,lo,hi,left⟩ := list P hp
    obtain ⟨j,l,h,right⟩ := list Q hq
    have nz : i • g + j • g ≠ 0 := by
      rw [← add_nsmul]
      exact mul_nz order (by omega) (by omega)
    exact no_reciprocal setup odd (mul_kill killed i) (mul_kill killed j) nz left right

theorem prime_kernel (setup : Parameters C F.1 F.2) (prime : Nat.Prime ell)
    (odd : ell%2=1) (killed : ell • g = 0) (base : Rep C D g) (finite : D.2 ≠ 0) :
    D.1 ≠ 0 ∧ separated (kernelList F D ell) := by
  haveI : Fact ell.Prime := ⟨prime⟩
  have nz : g ≠ 0 := mt base.z_zero.mpr finite
  exact ⟨(both setup.co odd killed nz base).1,
    kernel_separated setup odd killed (addOrderOf_eq_prime killed nz) base⟩

#print axioms point_exists
#print axioms odd_two
#print axioms both
#print axioms no_reciprocal
#print axioms mul_kill
#print axioms mul_nz
#print axioms tail_represented
#print axioms list_represented
#print axioms kernel_separated
#print axioms prime_kernel
end Chord.ActionLinks.Geometry
