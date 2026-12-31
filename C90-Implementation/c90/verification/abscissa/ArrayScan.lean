import ArrayAttempt

/-! Digit-level public scan. The next x is obtained by adding the
    Montgomery one. The loop terminates on zero, rejection, or a
    certificate. A fuel parameter permits a structural recursion. -/
namespace Chord.Abscissa.Array
open Chord.C90.ZWords Chord.Affine Chord.Validation Chord.Abscissa.OrderLoop

variable {h : ℕ} {c : FieldCtx h} {F : Point} {f : Pair h}
variable {qs : List ℕ} {s : ℕ → Bool} {xs acc : Digits} {x : R h}

def scan (k : Constants c) (F : Point) (qs : List ℕ) :
    ℕ → Digits → (ℕ → Bool) → Digits → Bool
  | 0, _, _, _ => false
  | fuel+1, xs, s, acc =>
    if zero c xs then false else
      match attempt k F qs s acc (xs,k.unit) with
      | .reject => false
      | .certify => true
      | .more s' bs => scan k F qs fuel (add c xs k.unit) s' bs

variable [Fact (2*h+1).Prime] {A : R h}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T]
variable {C : Chart A 1 G} {W : Chart A (-1) T}

theorem scan_exact (k : Constants c) (fac : Factors c qs) (cfg : Setup C W f.1 f.2)
    (ef : Encodes c F f) (fuel : ℕ) (rx : Represents c xs x)
    (wx : Chord.C90.ZWords.Words c acc (covered qs s).prod)
    (lower : x=0 ∨ 2 ≤ x.val) :
    scan k F qs fuel xs s acc =
      loop f.1 f.2 qs s ((abscissae (2*h+1) fuel x.val).map (input (2*h+1))) := by
  classical
  induction fuel generalizing x xs s acc with
  | zero => rfl
  | succ fuel ih =>
    rw [scan,zero_exact rx,abscissae]
    simp only [decide_eq_true_eq,ZMod.val_eq_zero]
    by_cases zero : x = 0
    · rw [if_pos zero,if_pos zero]
      rfl
    rw [if_neg zero,if_neg zero,List.map_cons,loop]
    let z := pair C W x.val
    have lift : Lift C W (input (2*h+1) x.val) z :=
      input_lift C W cfg.shape cfg.disc x.val (lower.resolve_left zero) (ZMod.val_lt x)
    have ed : Encodes c (xs,k.unit) (input (2*h+1) x.val) := by
      rw [input,ZMod.natCast_zmod_val]
      exact ⟨rx,unit_exact k⟩
    rw [attempt_exact k fac cfg ef ed lift wx,branch cfg s lift]
    by_cases ann : (2*h+1+1) • z = 0
    case neg =>
      rw [if_pos ann,if_pos ann]
    rw [if_neg (not_not.mpr ann),if_neg (not_not.mpr ann)]
    by_cases exhausted : missing qs s = []
    · rw [if_pos exhausted,if_pos exhausted]
    rw [if_neg exhausted,if_neg exhausted,tree_exact cfg fac.primes fac.shape s lift ann,
        Option.some_bind,if_pos (fresh_hits fac.primes.1 s z)]
    have cut := consumed fac z wx
    by_cases start : stop (2*h+1) (covered qs s).prod (walk qs s z) = true
    · rw [if_pos start] at cut
      rw [cut]
      simp only [start,if_true]
    rw [if_neg start] at cut
    obtain ⟨ys,run,ok⟩ := cut
    rw [run]
    simp only [if_neg start]
    have shape := cfg.shape
    have val : (x+1).val = (x.val + 1)%(2*h+1) := by
      rw [ZMod.val_add,ZMod.val_one_eq_one_mod,Nat.mod_eq_of_lt (by omega : 1 < 2*h+1)]
    have next : x+1=0 ∨ 2 ≤ (x+1).val := by
      rw [← ZMod.val_eq_zero,val]
      have lt := ZMod.val_lt x
      by_cases last : x.val+1=2*h+1
      · exact Or.inl (by rw [last,Nat.mod_self])
      · rw [Nat.mod_eq_of_lt (by omega : x.val+1 < 2*h+1)]
        exact Or.inr (Nat.le_succ_of_le (lower.resolve_left zero))
    rw [← val]
    exact ih (encoded_add rx (unit_exact k)) ok next

theorem initial_scan (k : Constants c) (fac : Factors c qs) (cfg : Setup C W f.1 f.2)
    (ef : Encodes c F f) (fuel : ℕ) (room : (2*h+1)-2 ≤ fuel) :
    scan k F qs fuel (two k) (fun _ => false) (scalarOne c) = check f.1 f.2 qs := by
  have shape := cfg.shape
  have big : 2 < 2*h+1 := by omega
  have val : (2 : R h).val = 2 := by rw [ZMod.val_two_eq_two_mod,Nat.mod_eq_of_lt big]
  have init : Chord.C90.ZWords.Words c (scalarOne c) (covered qs (fun _ => false)).prod := by
    simpa [covered] using scalar_one c
  rw [scan_exact k fac cfg ef fuel (two_exact k) init (Or.inr (by rw [val])),val,check,
      abscissae_exact fuel (by decide) big room,
      abscissae_exact (2*h+1) (by decide) big (by omega)]

#print axioms scan_exact
#print axioms initial_scan
end Chord.Abscissa.Array
