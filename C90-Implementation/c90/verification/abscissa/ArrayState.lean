import ArrayScalars

/-! A collector may reject, certify, or hand the updated state to its
    continuation. The stop check occurs immediately after each new leaf. -/
namespace Chord.Abscissa.Array
open Chord.C90.ZWords Chord.Validation Chord.Abscissa.OrderLoop

variable {h : ℕ} {c : FieldCtx h} {s : ℕ → Bool}
variable {xs : Digits} {a q : ℕ} {qs : List ℕ}

inductive Exit
  | reject
  | certify
  | more (s : ℕ → Bool) (bound : Digits)

def resume (out : Exit) (f : (ℕ → Bool) → Digits → Exit) :=
  match out with
  | .more s bound => f s bound
  | _ => out

def mark (s : ℕ → Bool) (q : ℕ) (i : ℕ) := s i || decide (i=q)

def step (c : FieldCtx h) (s : ℕ → Bool) (xs : Digits) (q : ℕ) :=
  if s q then Exit.reject else
    let ys := scaleBy c xs q
    if bound c ys then Exit.certify else Exit.more (mark s q) ys

def consume (c : FieldCtx h) : List ℕ → (ℕ → Bool) → Digits → Exit
  | [], s, xs => .more s xs
  | q::qs, s, xs => resume (step c s xs q) (consume c qs)

theorem consume_append (c : FieldCtx h) (us vs : List ℕ) (s : ℕ → Bool) (xs : Digits) :
    consume c (us++vs) s xs = resume (consume c us s xs) (consume c vs) := by
  induction us generalizing s xs with
  | nil => rfl
  | cons q qs ih =>
    rw [List.cons_append,consume,consume]
    cases step c s xs q with
    | reject => rfl
    | certify => rfl
    | more s' ys => exact ih s' ys

theorem update_cons (s : ℕ → Bool) (q : ℕ) (qs : List ℕ) :
    update s (q::qs) = update (mark s q) qs := by
  funext i
  simp [update,mark,Bool.or_assoc]

theorem fresh_cons (new : fresh s (q::qs) = true) :
    s q = false ∧ fresh (mark s q) qs = true := by
  simp only [fresh,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true,List.nodup_cons,
    Bool.not_eq_true'] at new ⊢
  refine ⟨new.2 q (by simp),new.1.2,?_⟩
  intro i hi
  have ne : i ≠ q := by rintro rfl; exact new.1.1 hi
  simp [mark,new.2 i (List.mem_cons_of_mem _ hi),ne]

theorem consume_exact (wx : Chord.C90.ZWords.Words c xs a)
    (d : Degrees c qs) (new : fresh s qs = true)
    (fit : a*qs.prod < c.B^c.cap) :
    if stop (2*h+1) a qs then consume c qs s xs = Exit.certify
    else ∃ ys, consume c qs s xs = Exit.more (update s qs) ys ∧
         Chord.C90.ZWords.Words c ys (a*qs.prod) := by
  induction qs generalizing s xs a with
  | nil =>
    have same : update s [] = s := by funext i; simp [update]
    simp [stop,consume,same,wx]
  | cons q qs ih =>
    have tail := d.sub (List.sublist_cons_of_sublist q (List.Sublist.refl qs))
    rw [List.prod_cons,← Nat.mul_assoc] at fit ⊢
    have le : a*q ≤ a*q*qs.prod := Nat.le_mul_of_pos_right _ tail.pos
    have scale := scale_exact wx (d q (by simp)).2 (lt_of_le_of_lt le fit)
    have fresh' := fresh_cons new
    simp only [stop,consume,step,fresh'.1,Bool.false_eq_true,if_false,update_cons]
    by_cases crossed : 4*(2*h+1) < (a*q)^2
    · simp [crossed,(bound_exact scale).mpr crossed,resume]
    · have stay : bound c (scaleBy c xs q) ≠ true := mt (bound_exact scale).mp crossed
      simp only [if_neg crossed,if_neg stay,resume]
      exact ih scale tail fresh'.2 fit

#print axioms consume_append
#print axioms update_cons
#print axioms fresh_cons
#print axioms consume_exact
end Chord.Abscissa.Array
