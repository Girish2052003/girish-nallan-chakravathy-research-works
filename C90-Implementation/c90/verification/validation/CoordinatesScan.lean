import Stopping

namespace Chord.Validation
open Chord.Certificates

def abscissae (p : ℕ) : ℕ → ℕ → List ℕ
  | 0, _ => []
  | n+1, x => if x = 0 then [] else x :: abscissae p n ((x+1)%p)

theorem abscissae_exact {p : ℕ} (fuel : ℕ) {x : ℕ} (hx : 0 < x)
    (lt : x < p) (room : p-x ≤ fuel) :
    abscissae p fuel x = List.range' x (p-x) := by
  induction fuel generalizing x with
  | zero => omega
  | succ n ih =>
    have step : p-x = (p-(x+1))+1 := by omega
    rw [abscissae,if_neg (Nat.ne_of_gt hx),step,List.range'_succ]
    by_cases h : x+1 = p
    · rw [h,Nat.mod_self,Nat.sub_self]
      cases n <;> simp [abscissae]
    · have hlt : x+1 < p := by omega
      rw [Nat.mod_eq_of_lt hlt,ih (by omega) hlt (by omega)]

variable {G T : Type} [AddCommGroup G] [AddCommGroup T]

/-- At each ordinary coordinate the selected curve point represents
    every curve point with that abscissa up to sign. The curve component
    of a twist-only representative may be zero. -/
structure Geometry (p : ℕ) (point : ℕ → G × T) where
  coord : G → ℕ
  range : ∀ x, coord x < p
  exceptional : ∀ x, coord x < 2 → (4:ℕ) • x = 0
  lift : ∀ x, 2 ≤ coord x → (point (coord x)).1 = x ∨ (point (coord x)).1 = -x

def representatives (p : ℕ) (point : ℕ → G × T) :=
  (abscissae p p 2).map point

def from_geometry {p : ℕ} (hp : 2 < p) {point : ℕ → G × T}
    (geo : Geometry p point) :
    Enumeration G p ((representatives p point).map Prod.fst) where
  coord := geo.coord
  range := geo.range
  exceptional := geo.exceptional
  enumerated := by
    intro x h lo
    have mem : geo.coord x ∈ abscissae p p 2 := by
      rw [abscissae_exact _ (by decide) hp (by omega)]
      exact List.mem_range'.mpr ⟨geo.coord x-2, by omega, by omega⟩
    have m := List.mem_map_of_mem (f:=@Prod.fst G T) (List.mem_map_of_mem (f:=point) mem)
    rcases geo.lift x h with he|he
    · exact Or.inl (he ▸ m)
    · exact Or.inr (he ▸ m)

def Ready (qs : List ℕ) :=
  PrimeList qs ∧ 2 < modulus qs ∧ Fits qs ∧ 4 * modulus qs < qs.prod * qs.prod

theorem ready : Ready factors128 ∧ Ready factors192 ∧ Ready factors256 :=
  ⟨⟨primes128,by decide +kernel,profiles_fit.1,capacity.1⟩,
   ⟨primes192,by decide +kernel,profiles_fit.2.1,capacity.2.1⟩,
   ⟨primes256,by decide +kernel,profiles_fit.2.2,capacity.2.2⟩⟩

theorem profile_order [DecidableEq G] [DecidableEq T] [Fintype G] [Fintype T]
    {qs : List ℕ} (cert : Ready qs) {point : ℕ → G × T}
    (sum : Fintype.card G + Fintype.card T = 2*(modulus qs+1))
    (hasse : Gap (Fintype.card G) (modulus qs+1) *
      Gap (Fintype.card G) (modulus qs+1) ≤ 4*modulus qs)
    (geo : Geometry (modulus qs) point) :
    accepts (modulus qs) qs (representatives (modulus qs) point) = true ↔
    Fintype.card G = modulus qs+1 ∧ Fintype.card T = modulus qs+1 :=
  order_iff (lt_trans (by decide : 0 < 2) cert.2.1) cert.1 cert.2.2.1.1 cert.2.2.2
    sum hasse (from_geometry cert.2.1 geo)

#print axioms abscissae_exact
#print axioms ready
#print axioms profile_order
end Chord.Validation
