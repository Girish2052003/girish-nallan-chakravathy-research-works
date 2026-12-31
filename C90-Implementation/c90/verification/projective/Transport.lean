import Preserve
namespace Chord.Projective
variable {K : Type} [Field K]

/-- Kernel list in the order visited by quotient. Products start at one. -/
def accumulate (ps : List (Point K)) (f : Point K → K) :=
  ps.foldl (fun u P => u*f P) 1

theorem vanishing (ps : List (Point K)) (f : Point K → K) :
    accumulate ps f = 0 → ∃ P ∈ ps, f P = 0 := by
  suffices ∀ u : K, u ≠ 0 → ps.foldl (fun t P => t*f P) u = 0 →
      ∃ P ∈ ps, f P = 0 from this 1 one_ne_zero
  induction ps with
  | nil => exact fun _ nz eq => (nz eq).elim
  | cons P ps ih =>
    intro u nz e
    by_cases z : f P = 0
    · exact ⟨P,List.mem_cons_self ..,z⟩
    obtain ⟨Q,mem,zero⟩ := ih _ (mul_ne_zero nz z) e
    exact ⟨Q,List.mem_cons_of_mem _ mem,zero⟩

/-- Finite nonzero members with no reciprocal pair, including a member
    with itself. This is a geometric premise about actual kernel lists. -/
def separated (ps : List (Point K)) :=
  (∀ P ∈ ps, P.1 ≠ 0 ∧ P.2 ≠ 0) ∧
  ∀ P ∈ ps, ∀ Q ∈ ps, P.1*Q.1 ≠ P.2*Q.2

def minusProd (ps : List (Point K)) := accumulate ps (fun P => P.1-P.2)
def plusProd (ps : List (Point K)) := accumulate ps (fun P => P.1+P.2)

theorem factors_ne {ps : List (Point K)} (sep : separated ps) :
    minusProd ps * plusProd ps ≠ 0 := by
  apply mul_ne_zero
  · intro e
    obtain ⟨P,mem,eq⟩ := vanishing ps (fun T => T.1-T.2) e
    exact sep.2 P mem P mem (by rw [sub_eq_zero.mp eq])
  · intro e
    obtain ⟨P,mem,eq⟩ := vanishing ps (fun T => T.1+T.2) e
    have r : P.1 = -P.2 := eq_neg_of_add_eq_zero_left eq
    exact sep.2 P mem P mem (by rw [r,neg_mul_neg])

def num (B P : Point K) :=
  (B.1+B.2)*(P.1-P.2)+(B.1-B.2)*(P.1+P.2)
def den (B P : Point K) :=
  (B.1+B.2)*(P.1-P.2)-(B.1-B.2)*(P.1+P.2)
def transport (ps : List (Point K)) (B : Point K) : Point K :=
  (B.1 * (accumulate ps (num B))^2, B.2 * (accumulate ps (den B))^2)

theorem transport_alive (two : (2 : K) ≠ 0) {ps : List (Point K)}
    (sep : separated ps) {B : Point K} (input : alive B) :
    alive (transport ps B) := by
  have numZero : accumulate ps (num B) = 0 →
      ∃ P ∈ ps, B.1 * P.1 = B.2 * P.2 := by
    intro e
    obtain ⟨P,mem,h⟩ := vanishing ps _ e
    refine ⟨P,mem,sub_eq_zero.mp ?_⟩
    rw [show num B P = 2*(B.1 * P.1 - B.2 * P.2) by unfold num; ring] at h
    exact (mul_eq_zero.mp h).resolve_left two
  have denZero : accumulate ps (den B) = 0 →
      ∃ Q ∈ ps, B.2 * Q.1 = B.1 * Q.2 := by
    intro e
    obtain ⟨Q,mem,h⟩ := vanishing ps _ e
    refine ⟨Q,mem,sub_eq_zero.mp ?_⟩
    rw [show den B Q = 2*(B.2 * Q.1 - B.1 * Q.2) by unfold den; ring] at h
    exact (mul_eq_zero.mp h).resolve_left two
  by_cases x : B.1 = 0
  · have z := input.resolve_left (not_not.mpr x)
    right
    refine mul_ne_zero z (pow_ne_zero 2 ?_)
    intro eq
    obtain ⟨Q,mem,h⟩ := denZero eq
    rw [x,zero_mul] at h
    exact mul_ne_zero z (sep.1 Q mem).1 h
  by_cases z : B.2 = 0
  · left
    refine mul_ne_zero x (pow_ne_zero 2 ?_)
    intro eq
    obtain ⟨P,mem,h⟩ := numZero eq
    rw [z,zero_mul] at h
    exact mul_ne_zero x (sep.1 P mem).1 h
  by_cases eq : accumulate ps (num B) = 0
  · right
    refine mul_ne_zero z (pow_ne_zero 2 ?_)
    intro eq'
    obtain ⟨P,pm,hp⟩ := numZero eq
    obtain ⟨Q,qm,hq⟩ := denZero eq'
    apply sep.2 P pm Q qm
    apply mul_left_cancel₀ x
    calc
      _ = (B.1*P.1)*Q.1 := by ring
      _ = (B.2*Q.1)*P.2 := by rw [hp]; ring
      _ = _ := by rw [hq]; ring
  · exact Or.inl (mul_ne_zero x (pow_ne_zero 2 eq))

#print axioms vanishing
#print axioms factors_ne
#print axioms transport_alive
end Chord.Projective
