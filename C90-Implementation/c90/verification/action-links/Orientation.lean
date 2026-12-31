import Quotient

/-! Reconstruction of the Legendre result, projected right-hand side and
    swap decision. Includes the zero coefficient and zero Legendre input. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
open Chord.Carriers (chi first)
open Source (Triple)

variable {h : ℕ} [Fact (2*h+1).Prime] {c : FieldCtx h} {qs : List ℕ}
variable {X A P : Digits} {x a r : R h} {D : Point} {d : Pair h}

def switch (k : Constants c) (qs : List ℕ) (X : Digits) :=
  decide ((1 - legendre k qs X).toNat / 2 = 1)

omit [Fact (2*h+1).Prime] in
theorem switch_test (k : Constants c) (fac : Factors c qs) (rx : Represents c X x) :
    (-1 ≤ legendre k qs X ∧ legendre k qs X ≤ 1) ∧
    (switch k qs X = true ↔ legendre k qs X = -1) := by
  have codes := character_digits c.width (rebuilt fac) c.hp c.len c.pm
      rx.1 k.active (encoding_eq rx) k.val
  rw [← symbol_code k qs rx] at codes
  have ran : legendre k qs X = 0 ∨ legendre k qs X = 1 ∨ legendre k qs X = -1 := by
    by_cases hz : x.val % (2*h+1) = 0
    · exact Or.inl (codes.1.mpr hz)
    by_cases sq : SquareClass x.val (2*h+1)
    · exact Or.inr (Or.inl (codes.2.1.mpr ⟨hz,sq⟩))
    · exact Or.inr (Or.inr (codes.2.2.mpr ⟨hz,sq⟩))
  simp only [switch,decide_eq_true_eq]
  omega

theorem switch_exact (k : Constants c) (fac : Factors c qs) (rx : Represents c X x) :
    switch k qs X = decide (chi x = -1) := by
  have m := c.spec.layout.2.2.2.2.1
  apply Bool.eq_iff_iff.mpr
  rw [(switch_test k fac rx).2,decide_eq_true_eq,symbol_exact k fac rx]
  have lt := ZMod.val_lt x
  constructor
  · intro test
    have ne : x ≠ 0 := by intro z; exact test.1 (by rw [z,ZMod.val_zero,Nat.zero_mod])
    apply (Carriers.choices m _ ne).resolve_left
    intro one
    have eq := congrArg ZMod.val one
    letI : Fact (1 < 2*h+1) := ⟨by omega⟩
    rw [chi,← ZMod.natCast_zmod_val x,← Nat.cast_pow,ZMod.val_natCast,ZMod.val_one] at eq
    exact test.2 ((euler_criterion c.spec.prime m test.1).mp eq)
  · intro neg
    have ne := Projective.nonsq_ne m neg
    refine ⟨?_,?_⟩
    · rw [Nat.mod_eq_of_lt lt]
      exact mt (ZMod.val_eq_zero x).mp ne
    · rw [square_iff]
      exact fun ⟨z,hz⟩ => Carriers.nonsquare m x neg z hz

theorem parameter_ok (a : R h) (lo : 2 ≤ r.val) (hi : r.val < (2*h+1)-1) :
    Carriers.denom a r ≠ 0 ∧ first a r * Carriers.denom a r = if a=0 then r else a := by
  letI : Fact (1 < 2*h+1) := ⟨by omega⟩
  have nz : r^2 - 1 ≠ 0 := by
    intro bad
    rcases sq_eq_one_iff.mp (sub_eq_zero.mp bad) with z|z
    · rw [z,ZMod.val_one] at lo
      omega
    · rw [z,ZMod.neg_val,if_neg one_ne_zero,ZMod.val_one] at hi
      omega
  by_cases z : a=0
  · simp [first,Carriers.denom,z]
  · simp [first,Carriers.denom,z,nz]

theorem primary_exact (k : Constants c) (u : ULong c) (ra : Represents c A a)
    (rp : Represents c P r) (lo : 2 ≤ r.val) (hi : r.val < (2*h+1)-1) :
    let z := Carriers.denom a r
    Encodes c (Source.primary k A P) (first a r*z,z) := by
  have px := pick_exact u ra rp (zero c A)
  have pz := pick_exact u (encoded_sub (square_exact rp) (unit_exact k)) (unit_exact k) (zero c A)
  simp only [Source.primary,zero_exact ra,decide_eq_true_eq,(parameter_ok a lo hi).2] at px pz ⊢
  exact ⟨px,pz⟩

theorem secondary_exact (ra : Represents c A a) (ed : Encodes c D d) :
    Encodes c (Source.secondary c A D) (a*d.2+d.1,0-(a*d.2+d.1)) := by
  have t := encoded_add (encoded_mul ra ed.2) ed.1
  exact ⟨t, encoded_sub (cleared_exact c) t⟩

theorem projected_exact {z : R h} (ra : Represents c A a) (ed : Encodes c D (x*z,z)) :
    let sec := Source.secondary c A D
    Represents c sec.2 ((-a-x)*z) ∧
    Represents c (Source.rhs c sec.1 D) (z^4*Carriers.rhs a x) := by
  have sec := secondary_exact ra ed
  have m := encoded_add (encoded_mul sec.1 ed.1) (square_exact ed.2)
  have t := encoded_mul (encoded_mul m ed.1) ed.2
  rw [show (-a-x)*z = 0-(a*z+x*z) by ring,
      show z^4*Carriers.rhs a x = (((a*z+x*z)*(x*z)+z^2)*(x*z))*z by
        unfold Carriers.rhs; ring]
  exact ⟨sec.2,t⟩

def orientation (a r : R h) :=
  decide (chi ((Carriers.denom a r)^4 * Carriers.rhs a (first a r)) = -1)

def assemble (k : Constants c) (A : Digits) (D : Point) (Y : Digits) (b : Bool) : Triple :=
  let pair := Source.exchange c D.1 Y b
  ⟨Abscissa.Array.Source.beginCurve k A,(pair.1,D.2),(pair.2,D.2)⟩

theorem assemble_exact {Y : Digits} (k : Constants c) (u : ULong c) (ra : Represents c A a)
    (ed : Encodes c D (first a r*Carriers.denom a r,Carriers.denom a r))
    (ry : Represents c Y ((-a-first a r)*Carriers.denom a r)) (b : Bool) :
    Models c (assemble k A D Y b) (Projective.carriersFrame a r b) := by
  have l := pick_exact u ed.1 ry b
  have t := pick_exact u ry ed.1 b
  have f := start_exact k ra
  cases b <;> exact ⟨f,⟨l,ed.2⟩,⟨t,ed.2⟩⟩

def carriers (k : Constants c) (qs : List ℕ) (A P : Digits) :=
  let D := Source.primary k A P
  let sec := Source.secondary c A D
  let b := switch k qs (Source.rhs c sec.1 D)
  assemble k A D sec.2 b

theorem carriers_exact (k : Constants c) (u : ULong c) (fac : Factors c qs)
    (ra : Represents c A a) (rp : Represents c P r)
    (lo : 2 ≤ r.val) (hi : r.val < (2*h+1)-1) :
    Models c (carriers k qs A P) (Projective.carriersFrame a r (orientation a r)) := by
  have prim := primary_exact k u ra rp lo hi
  have proj := projected_exact ra prim
  simp only [carriers,switch_exact k fac proj.2]
  exact assemble_exact k u ra prim proj.1 _

theorem sorted_rhs (m : (2*h+1)%4=3) (valid : chi (a^2-4) = -1)
    (lo : 2 ≤ r.val) (hi : r.val < (2*h+1)-1) :
    let x := first a r
    let y := -a-x
    let b := orientation a r
    chi (Carriers.rhs a (if b then y else x)) = 1 ∧
    chi (Carriers.rhs a (if b then x else y)) = -1 := by
  letI : Fact (2 < 2*h+1) := ⟨by omega⟩
  obtain ⟨_,_,_,_,opp,proj,pm⟩ := Carriers.carrier_pair m a r valid lo hi
  simp only [orientation,proj,decide_eq_true_eq]
  rcases pm with e|e
  · simp [opp,e,Ne.symm (ZMod.neg_one_ne_one (n:=2*h+1))]
  · simp [opp,e]

#print axioms switch_test
#print axioms switch_exact
#print axioms parameter_ok
#print axioms primary_exact
#print axioms secondary_exact
#print axioms projected_exact
#print axioms assemble_exact
#print axioms carriers_exact
#print axioms sorted_rhs
end Chord.ActionLinks
