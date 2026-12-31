import ArrayScan

/-! Complete public acceptance predicate in the digit value model.
    Rejections at the entry guards require no curve charts. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.ZWords Chord.Affine Chord.Validation

variable {h : ℕ} {c : FieldCtx h} {qs : List ℕ}
variable {xs : Digits} {a : ℕ} {x : R h}

def remaining (x : R h) := if x=0 then 0 else (2*h+1)-x.val

theorem decreases (c : FieldCtx h) (nz : x ≠ 0) :
    remaining (x+1) + 1 = remaining x := by
  have shape := c.spec.layout.2.2.2.2.1
  have val : (x+1).val = (x.val+1)%(2*h+1) := by
    rw [ZMod.val_add,ZMod.val_one_eq_one_mod,Nat.mod_eq_of_lt (by omega : 1 < 2*h+1)]
  have lt := ZMod.val_lt x
  rw [remaining,remaining,if_neg nz]
  by_cases last : x.val+1 = 2*h+1
  · have eq : x+1=0 := by rw [← ZMod.val_eq_zero,val,last,Nat.mod_self]
    rw [if_pos eq]
    omega
  · rw [Nat.mod_eq_of_lt (by omega : x.val+1 < 2*h+1)] at val
    have ne : x+1≠0 := by rw [ne_eq,← ZMod.val_eq_zero,val]; omega
    rw [if_neg ne,val]
    omega

theorem stable (k : Constants c) (F : Point) (qs : List ℕ)
    (fuel extra : ℕ) (s : ℕ → Bool) (acc : Digits) (rx : Represents c xs x)
    (room : remaining x ≤ fuel) :
    scan k F qs (extra+fuel) xs s acc = scan k F qs fuel xs s acc := by
  induction fuel generalizing x xs s acc with
  | zero =>
    have zero : x=0 := by
      by_contra miss
      rw [remaining,if_neg miss] at room
      have := ZMod.val_lt x
      omega
    cases extra <;> simp [scan,zero_exact rx,zero]
  | succ fuel ih =>
    rw [Nat.add_succ,scan,scan,zero_exact rx]
    simp only [decide_eq_true_eq]
    split
    · rfl
    next nz =>
      rw [← decreases c nz] at room
      cases attempt k F qs s acc (xs,k.unit) with
      | reject => rfl
      | certify => rfl
      | more s' ys => exact ih s' ys (encoded_add rx (unit_exact k)) (by omega)

def valid (k : Constants c) (qs : List ℕ) (xs : Digits) :=
  if qs.length=0 ∨ 131<qs.length ∨ compare c xs (padded c.cap c.ps) ≥ 0 then false
  else
    let a := xs.take c.n
    if gate k a ≠ -1 then false
    else scan k (start k a) qs (2*h+1) (two k) (fun _ => false) (scalarOne c)

theorem invalid_count (k : Constants c) (xs : Digits)
    (bad : qs.length = 0 ∨ 131 < qs.length) : valid k qs xs = false := by
  rw [valid,if_pos (by tauto)]

theorem above_modulus (k : Constants c) (qs : List ℕ)
    (wx : Chord.C90.ZWords.Words c xs a) (bad : 2*h+1 ≤ a) : valid k qs xs = false := by
  have cmp : 0 ≤ compare c xs (padded c.cap c.ps) :=
    le_of_not_gt (mt (compare_modulus wx).mp (not_lt.mpr bad))
  rw [valid,if_pos (Or.inr (Or.inr cmp))]

variable [Fact (2*h+1).Prime]

theorem invalid_disc (k : Constants c) (qs : List ℕ)
    (wx : Chord.C90.ZWords.Words c xs a) (bad : ¬ Admissible (decode c a)) :
    valid k qs xs = false := by
  by_cases small : a < 2*h+1
  case neg => exact above_modulus k qs wx (le_of_not_gt small)
  have no := mt (gate_exact k (canonical_input wx small).2).2.2.mp bad
  simp [valid,no]

theorem singular (k : Constants c) (qs : List ℕ)
    (wx : Chord.C90.ZWords.Words c xs a)
    (bad : decode c a=2 ∨ decode c a= -2) : valid k qs xs = false := by
  apply invalid_disc k qs wx
  intro disc
  apply disc 0
  rcases bad with bad|bad <;> rw [bad] <;> ring

variable {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]

/-- Every input has an acceptance criterion, including malformed
    integer representatives. The charts are required only for
    coefficients admitted by the character test. -/
theorem valid_iff (k : Constants c) (fac : Factors c qs)
    (capacity : 4*(2*h+1) < qs.prod * qs.prod)
    (wx : Chord.C90.ZWords.Words c xs a) (eq : decode c a = x)
    (C : Admissible x → Chart x 1 G) (W : Admissible x → Chart x (-1) T)
    (left : ∀ adm, Secants (C adm)) (right : ∀ adm, Secants (W adm))
    (hasse : Admissible x →
      Gap (Fintype.card G) (2*h+1+1) * Gap (Fintype.card G) (2*h+1+1) ≤ 4*(2*h+1)) :
    valid k qs xs = true ↔
      0 < qs.length ∧ qs.length ≤ 131 ∧ a < 2*h+1 ∧ Admissible x ∧
      Fintype.card G = 2*h+1+1 ∧ Fintype.card T = 2*h+1+1 := by
  by_cases count : 0 < qs.length ∧ qs.length ≤ 131
  case neg =>
    rw [invalid_count k xs (by omega : qs.length = 0 ∨ 131 < qs.length)]
    exact iff_of_false (by decide) (fun e => count ⟨e.1,e.2.1⟩)
  by_cases small : a < 2*h+1
  case neg => simp [above_modulus k qs wx (le_of_not_gt small),small]
  by_cases good : Admissible x
  case neg =>
    have ng : ¬ Admissible (decode c a) := eq.symm ▸ good
    simp [invalid_disc k qs wx ng,good]
  have adm := (canonical_input wx small).2
  rw [eq] at adm
  have pass := (gate_exact k adm).2.2.mpr good
  have cmp := (compare_modulus wx).mpr small
  have shape := c.spec.layout.2.2.2.2.1
  have setup : Setup (C good) (W good) ((x+2)/4) 1 :=
    ⟨shape,good,left good,right good,standard_ratio (two_ne shape) x⟩
  have run := initial_scan k fac setup (start_ratio k adm) (2*h+1) (by omega)
  have check := check_iff setup fac.primes fac.shape capacity (hasse good)
  rw [valid,if_neg (by omega : ¬(qs.length=0 ∨ 131<qs.length ∨
    compare c xs (padded c.cap c.ps) ≥ 0))]
  simp only [pass,ne_eq,not_true_eq_false,if_false,run,check,
    count.1,count.2,small,good,true_and]

#print axioms decreases
#print axioms stable
#print axioms invalid_count
#print axioms above_modulus
#print axioms invalid_disc
#print axioms singular
#print axioms valid_iff
end Chord.Abscissa.Array
