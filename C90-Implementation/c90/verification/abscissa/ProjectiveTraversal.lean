import CurveTwist

/-! A projective refinement of the divisor-tree traversal. A failed
    scalar multiplication, insufficient fuel or a zero-X leaf returns
    none. The equality theorem excludes these failures on the indicated
    mathematical inputs. -/
namespace Chord.Abscissa
open Chord.Affine Chord.Validation Chord.Certificates

variable {p : ℕ} [Fact p.Prime] {A n d : ZMod p}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T} {D : XP p} {z : G × T}

def collect (n d : ZMod p) : ℕ → List ℕ → XP p → Option (List ℕ)
  | 0, qs, _ => if qs = [] then some [] else none
  | fuel+1, qs, Y =>
    if Y.2 = 0 then some [] else
    if qs.length ≤ 1 then (if Y.1 = 0 then none else some qs) else
    let l := qs.take (qs.length / 2)
    let r := qs.drop (qs.length / 2)
    (checked n d Y l.prod).bind fun R =>
    (collect n d fuel r R).bind fun first =>
    (checked n d Y r.prod).bind fun L =>
    (collect n d fuel l L).bind fun second =>
    some (first ++ second)

def tree (n d : ZMod p) (qs : List ℕ) (s : ℕ → Bool) (D : XP p) :=
  let rest := missing qs s
  (checked n d D (4*(covered qs s).prod)).bind (collect n d rest.length rest)

def OddFactors (qs : List ℕ) := ∀ q ∈ qs, q%2 = 1

theorem product_pos {qs : List ℕ} (odds : OddFactors qs) : 0 < qs.prod := by
  apply Nat.pos_of_ne_zero
  apply List.prod_ne_zero
  intro zero
  have t := odds 0 zero
  omega

variable {qs : List ℕ} [DecidableEq G] [DecidableEq T] (cfg : Setup C W n d)

include cfg in
theorem collect_exact (fuel : ℕ) (room : qs.length ≤ fuel) (odds : OddFactors qs)
    (lift : Lift C W D z) (ann : qs.prod • z = 0) :
    collect n d fuel qs D = some (visit fuel qs z) := by
  induction fuel generalizing qs D z with
  | zero =>
    have nil := List.eq_nil_of_length_eq_zero (show qs.length = 0 by omega)
    rw [nil,collect,if_pos rfl,visit]
  | succ k ih =>
    rw [collect,visit]
    by_cases zero : z = 0
    · rw [if_pos (lift.zero_test.mpr zero),if_pos zero]
    rw [if_neg (mt lift.zero_test.mp zero),if_neg zero]
    by_cases small : qs.length ≤ 1
    · rw [if_pos small,if_pos small]
      cases qs with
      | nil =>
        rw [List.prod_nil,one_smul] at ann
        exact (zero ann).elim
      | cons q rest =>
        have e : rest = [] := List.eq_nil_of_length_eq_zero (by rw [List.length_cons] at small; omega)
        subst rest
        rw [List.prod_singleton] at ann
        have nz := mt lift.zero_test.mp zero
        rw [if_neg (lift.odd_leaf (odds q (by simp)) ann nz)]
    rw [if_neg small,if_neg small]
    let l := qs.take (qs.length / 2)
    let r := qs.drop (qs.length / 2)
    have both : l++r = qs := List.take_append_drop _ _
    have hl : l.length ≤ k := by unfold l; rw [List.length_take]; omega
    have hr : r.length ≤ k := by unfold r; rw [List.length_drop]; omega
    have ol : OddFactors l := fun q h => odds q (both ▸ List.mem_append_left _ h)
    have oright : OddFactors r := fun q h => odds q (both ▸ List.mem_append_right _ h)
    have kn : r.prod • l.prod • z = 0 := by
      rw [← mul_nsmul,← List.prod_append,both,ann]
    have km : l.prod • r.prod • z = 0 := by
      rw [← mul_nsmul,Nat.mul_comm,← List.prod_append,both,ann]
    have right := lift.success cfg (product_pos ol)
    have left := lift.success cfg (product_pos oright)
    have tr := ih hr oright right.2 kn
    have tl := ih hl ol left.2 km
    unfold l at right tr tl
    unfold r at left tr tl
    simp only [right.1,left.1,tr,tl,Option.bind_some,Option.some_bind]

include cfg in
theorem tree_exact (pr : PrimeList qs) (shape : 4*qs.prod = p+1)
    (s : ℕ → Bool) (lift : Lift C W D z) (ann : (p+1) • z = 0) :
    tree n d qs s D = some (walk qs s z) := by
  have ol : OddFactors (covered qs s) :=
    fun q h => (pr.2 _ (List.mem_filter.mp h).1).2
  have oright : OddFactors (missing qs s) :=
    fun q h => (pr.2 _ (List.mem_filter.mp h).1).2
  have perm : (covered qs s ++ missing qs s).Perm qs := List.filter_append_perm s qs
  have kill : (missing qs s).prod • (4*(covered qs s).prod) • z = 0 := by
    rw [← mul_nsmul,Nat.mul_assoc,← List.prod_append,perm.prod_eq,shape,ann]
  have first := lift.success cfg (Nat.mul_pos (by decide : 0 < 4) (product_pos ol))
  have rest := collect_exact cfg _ le_rfl oright first.2 kill
  simp only [tree,first.1,Option.some_bind,rest,walk]

#print axioms product_pos
#print axioms collect_exact
#print axioms tree_exact
end Chord.Abscissa
