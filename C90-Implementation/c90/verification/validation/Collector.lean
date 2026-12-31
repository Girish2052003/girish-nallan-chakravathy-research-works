import Order
import Comparison

namespace Chord.Validation
open Chord.Certificates Chord.C90.Limbs Chord.C90.Montgomery

/-- At each recursive call, take the indicated half and multiply the
    point by the product of the opposite half. The relation permits any
    split, including the floor-half split used by the C collector. -/
inductive Route {G : Type} [AddGroup G] : List ℕ → G → ℕ → G → Prop where
  | leaf (q : ℕ) (y : G) : Route [q] y q y
  | right {left right : List ℕ} {y z : G} {q : ℕ}
      (tail : Route right (left.prod • y) q z) : Route (left ++ right) y q z
  | left {left right : List ℕ} {y z : G} {q : ℕ}
      (tail : Route left (right.prod • y) q z) : Route (left ++ right) y q z

variable {G T : Type} [AddGroup G] [AddGroup T] {p q : ℕ}

theorem route_witness {x y z : G} {b : ℕ} {qs : List ℕ}
    (path : Route qs y q z) (start : Node G p b qs x y) (nz : z ≠ 0) : Leaf G p q := by
  induction path generalizing b with
  | leaf => exact singleton start nz
  | right _ ih => exact ih (children start).1 nz
  | left _ ih => exact ih (children start).2 nz

def Selected (G : Type) [AddGroup G] (p : ℕ) (qs : List ℕ) (q : ℕ) :=
  ∃ (previous remaining : List ℕ) (x z : G),
    (previous ++ remaining).Perm qs ∧ (p+1) • x = 0 ∧
    Route remaining ((4*previous.prod) • x) q z ∧ z ≠ 0

theorem selected_leaf {qs : List ℕ} (shape : 4*qs.prod = p+1)
    (path : Selected G p qs q) : Leaf G p q := by
  obtain ⟨prior,rest,x,z,perm,hx,r,nz⟩ := path
  have prod := perm.prod_eq
  rw [List.prod_append] at prod
  exact route_witness r (root_node (by rw [prod,shape]) hx) nz

def Fits (qs : List ℕ) : Prop :=
  4*qs.prod = modulus qs + 1 ∧ 4 * modulus qs < (2^16)^65 ∧ 4 * modulus qs < (2^32)^33

set_option maxRecDepth 8192 in
set_option maxHeartbeats 1500000 in
theorem profiles_fit : Fits factors128 ∧ Fits factors192 ∧ Fits factors256 := by
  unfold Fits
  decide +kernel

/-- The order result now uses the checked arithmetic comparison on
    limb arrays. The group-theoretic and representation premises describe
    what the concrete curve and projective execution must supply. -/
theorem collector_sound [Fintype G] [Fintype T]
    {qs seen xs ys : List ℕ} {U B : ℕ}
    (factors : PrimeList qs) (shape : 4*qs.prod = p+1)
    (once : seen.Nodup) (subset : seen ⊆ qs)
    (paths : ∀ l ∈ seen, Selected G p qs l ∨ Selected T p qs l)
    (sum : Fintype.card G + Fintype.card T = 2*(p+1))
    (hasse : Gap (Fintype.card G) (p+1) * Gap (Fintype.card G) (p+1) ≤ 4*p)
    (hu : B*B ≤ U) (hb : 4<B) (hx : good B xs) (hp : good B ys)
    (len : xs.length = ys.length) (room : 4*p < B^ys.length)
    (ctx : number B ys = p) (acc : number B xs = seen.prod)
    (accepted : boundTest U B xs ys = true) :
    Fintype.card G = p+1 ∧ Fintype.card T = p+1 := by
  have threshold := (bound_exact hu hb hx hp len (by rwa [ctx])).mp accepted
  rw [ctx,acc] at threshold
  exact valid_order factors once subset
    (fun l h => (paths l h).imp (selected_leaf shape) (selected_leaf shape)) sum hasse threshold

#print axioms route_witness
#print axioms selected_leaf
#print axioms profiles_fit
#print axioms collector_sound
end Chord.Validation
