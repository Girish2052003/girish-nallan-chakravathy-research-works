import Rejection

/-! Exact decomposition of random bytes into independent choices. Each
    tape contains n nibbles, with one signed exponent per nibble. -/
namespace Chord.Tapes
open Fintype Chord.Counting
open scoped Classical
noncomputable section

abbrev Tape (n : ℕ) := Fin n → Fin 16
abbrev Upper (n : ℕ) := Fin n → Fin 8
abbrev Lower (n : ℕ) := Fin n → Fin 2
abbrev Coin (n s : ℕ) := Tape n × Fin (2^s)

theorem tape_card (n : ℕ) : card (Tape n) = 16^n := by rw [card_fun,card_fin,card_fin]
theorem upper_card (n : ℕ) : card (Upper n) = 8^n := by rw [card_fun,card_fin,card_fin]
theorem lower_card (n : ℕ) : card (Lower n) = 2^n := by rw [card_fun,card_fin,card_fin]
theorem coin_card (n s : ℕ) : card (Coin n s) = 16^n * 2^s := by
  rw [card_prod,tape_card,card_fin]

theorem coin_bits (n s : ℕ) : card (Coin n s) = 2^(4*n+s) := by
  rw [coin_card,Nat.pow_add,Nat.pow_mul]

variable {n s : ℕ}

def upper (t : Tape n) : Upper n := fun i => ⟨(t i).val / 2,by have := (t i).isLt; omega⟩
def lower (t : Tape n) : Lower n := fun i => ⟨(t i).val % 2,by omega⟩
def combine (h : Upper n) (l : Lower n) : Tape n :=
  fun i => ⟨2*(h i).val + (l i).val,by have := (h i).isLt; have := (l i).isLt; omega⟩

theorem upper_lower (t : Tape n) : combine (upper t) (lower t) = t := by
  funext i
  exact Fin.ext (Nat.div_add_mod _ _)

theorem combine_upper (h : Upper n) (l : Lower n) : upper (combine h l) = h := by
  funext i
  apply Fin.ext
  change (2*(h i).val + (l i).val)/2 = (h i).val
  have := (l i).isLt
  omega

theorem combine_lower (h : Upper n) (l : Lower n) : lower (combine h l) = l := by
  funext i
  apply Fin.ext
  change (2*(h i).val + (l i).val)%2 = (l i).val
  have := (l i).isLt
  omega

def splitTape (n : ℕ) : Tape n ≃ Upper n × Lower n where
  toFun := fun t => (upper t,lower t)
  invFun := fun v => combine v.1 v.2
  left_inv := upper_lower
  right_inv := fun v => Prod.ext (combine_upper v.1 v.2) (combine_lower v.1 v.2)

theorem halves_uniform (u : Upper n) (l : Lower n) :
    mass (fun t : Tape n => (upper t,lower t)) (u,l) =
      (1 / (8^n : ℚ)) * (1 / (2^n : ℚ)) := by
  change mass (splitTape n) (u,l) = _
  rw [mass_bijective _ (splitTape n).bijective,tape_card,Nat.cast_pow,div_mul_div_comm,
    one_mul,← mul_pow,Nat.cast_ofNat]
  rw [show (8:ℚ)*2=16 by ring]

/-- Nibbles are indexed from the most significant end, as in exponents. -/
def digits (n : ℕ) (u : Fin (16^n)) : Tape n := fun i =>
  ⟨u.val / 16^(n-1-i.val) % 16, Nat.mod_lt _ (by decide)⟩

def signed (t : Tape n) (i : Fin n) : ℤ := (t i).val - (8 : ℤ)

theorem signed_digit (u : Fin (16^n)) (i : Fin n) :
    signed (digits n u) i = (↑(u.val / 16^(n-1-i.val) % 16) : ℤ) - 8 := rfl

theorem signed_range (t : Tape n) (i : Fin n) : -8 ≤ signed t i ∧ signed t i ≤ 7 := by
  unfold signed
  have := (t i).isLt
  omega

theorem raw_unique {x y : ℕ} (a : x < 16^n) (b : y < 16^n)
    (same : ∀ i, i < n → x/16^i % 16 = y/16^i % 16) : x = y := by
  induction n generalizing x y with
  | zero => rw [Nat.pow_zero] at a b; omega
  | succ k ih =>
    rw [Nat.pow_succ] at a b
    have low := same 0 (Nat.succ_pos _)
    rw [Nat.pow_zero,Nat.div_one,Nat.div_one] at low
    have high : x/16 = y/16 := by
      apply ih ((Nat.div_lt_iff_lt_mul (by decide : 0 < 16)).mpr a)
        ((Nat.div_lt_iff_lt_mul (by decide : 0 < 16)).mpr b)
      intro i hi
      have z := same (i+1) (Nat.succ_lt_succ hi)
      rw [Nat.pow_succ,Nat.mul_comm _ 16,← Nat.div_div_eq_div_mul,← Nat.div_div_eq_div_mul] at z
      exact z
    omega

theorem digits_bijective (n : ℕ) : Function.Bijective (digits n) := by
  apply (Fintype.bijective_iff_injective_and_card _).mpr
  refine ⟨?_,by rw [card_fin,tape_card]⟩
  intro x y he
  apply Fin.ext
  apply raw_unique x.isLt y.isLt
  intro i hi
  let j : Fin n := ⟨n-1-i,by omega⟩
  have eq := congrArg Fin.val (congrFun he j)
  change x.val / 16^(n-1-j.val) % 16 = y.val / 16^(n-1-j.val) % 16 at eq
  rw [show n-1-j.val = i by change n-1-(n-1-i)=i; omega] at eq
  exact eq

def nibbleEquiv (n : ℕ) : Fin (16^n) ≃ Tape n := Equiv.ofBijective _ (digits_bijective n)

def radix (k m : ℕ) (positive : 0 < m) : Fin (k*m) ≃ Fin k × Fin m where
  toFun := fun u => (⟨u.val/m,(Nat.div_lt_iff_lt_mul positive).mpr u.isLt⟩,
    ⟨u.val%m,Nat.mod_lt _ positive⟩)
  invFun := fun v => ⟨v.1.val*m+v.2.val,by
    have z := Nat.mul_le_mul_right m v.1.isLt
    rw [Nat.succ_mul] at z
    have := v.2.isLt
    omega⟩
  left_inv := by
    intro u
    apply Fin.ext
    change u.val/m*m + u.val%m = u.val
    rw [Nat.mul_comm,Nat.div_add_mod]
  right_inv := by
    intro v
    apply Prod.ext <;> apply Fin.ext
    · change (v.1.val*m+v.2.val)/m = v.1.val
      rw [Nat.mul_comm,Nat.mul_add_div positive,Nat.div_eq_of_lt v.2.isLt,Nat.add_zero]
    · change (v.1.val*m+v.2.val)%m = v.2.val
      rw [Nat.mul_comm,Nat.mul_add_mod,Nat.mod_eq_of_lt v.2.isLt]

def coinEquiv (n s : ℕ) : Fin (16^n*2^s) ≃ Coin n s :=
  (radix (16^n) (2^s) (Nat.pow_pos (by decide))).trans
    (Equiv.prodCongr (nibbleEquiv n) (Equiv.refl _))

/-- Drop unused high bits of a whole-byte XOF output. -/
def trim {m : ℕ} {Y : Type} (e : Fin m ≃ Y) (k : ℕ) (pos : 0 < m) :
    Fin (k*m) ≃ Y × Fin k :=
  (radix k m pos).trans ((Equiv.prodComm _ _).trans (Equiv.prodCongr e (Equiv.refl _)))

theorem trimmed_value {m : ℕ} {Y : Type} (e : Fin m ≃ Y) (k : ℕ) (pos : 0 < m)
    (u : Fin (k*m)) : (trim e k pos u).1 = e ⟨u.val%m,Nat.mod_lt _ pos⟩ := rfl

theorem coin_split (k : ℕ) (raw : Fin (k*(16^n*2^s))) :
    let c := (trim (coinEquiv n s) k
      (Nat.mul_pos (Nat.pow_pos (by decide)) (Nat.pow_pos (by decide))) raw).1
    c.1 = digits n ⟨(raw.val/2^s)%16^n,Nat.mod_lt _ (Nat.pow_pos (by decide))⟩ ∧
    c.2.val = raw.val%2^s := by
  constructor
  · apply congrArg (digits n)
    exact Fin.ext (Nat.mod_mul_left_div_self _ _ _)
  · exact Nat.mod_mul_left_mod _ _ _

variable {U A B Y : Type}

def splitVector (e : U ≃ A × B) (t : ℕ) :
    List.Vector U t ≃ List.Vector A t × (Fin t → B) :=
  (Equiv.vectorEquivFin U t).trans
    ((Equiv.arrowCongr (Equiv.refl _) e).trans
      ((Equiv.arrowProdEquivProdArrow (Fin t) (fun _ => A) (fun _ => B)).trans
        (Equiv.prodCongr (Equiv.vectorEquivFin A t).symm (Equiv.refl _))))

theorem split_projection (e : U ≃ A × B) (t : ℕ) (v : List.Vector U t) :
    (splitVector e t v).1 = v.map (fun x => (e x).1) := by
  apply (Equiv.vectorEquivFin A t).injective
  change Equiv.vectorEquivFin A t ((Equiv.vectorEquivFin A t).symm
    (fun i => (e (v.get i)).1)) = _
  rw [Equiv.apply_symm_apply]
  funext i
  exact (List.Vector.get_map v (fun x => (e x).1) i).symm

variable [Fintype U] [Fintype A] [Fintype B] [Nonempty B]

theorem trim_preserves (e : U ≃ A × B) (f : A → Y) (y : Y) :
    mass (fun u => f (e u).1) y = mass f y :=
  (mass_reindex (fun p : A × B => f p.1) e y).trans (mass_project f y)

/-- The same law holds jointly over a fixed batch of independent inputs. -/
theorem trim_batch (e : U ≃ A × B) (t : ℕ) (f : List.Vector A t → Y) (y : Y) :
    mass (fun v : List.Vector U t => f (v.map (fun x => (e x).1))) y = mass f y := by
  have h := trim_preserves (splitVector e t) f y
  simpa only [split_projection] using h

#print axioms tape_card
#print axioms upper_card
#print axioms lower_card
#print axioms coin_card
#print axioms coin_bits
#print axioms upper_lower
#print axioms combine_upper
#print axioms combine_lower
#print axioms halves_uniform
#print axioms signed_digit
#print axioms signed_range
#print axioms raw_unique
#print axioms digits_bijective
#print axioms trimmed_value
#print axioms coin_split
#print axioms split_projection
#print axioms trim_preserves
#print axioms trim_batch
end
end Chord.Tapes
