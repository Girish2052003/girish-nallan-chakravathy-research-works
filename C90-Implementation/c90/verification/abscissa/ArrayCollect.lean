import ArrayCall
import ArrayState

/-! Digit-level collector with short-circuiting. The call for the lower
    half occurs only on continuation from the upper half. The proof
    relates it to the full mathematical leaf list without making the
    implementation visit any unused leaves. -/
namespace Chord.Abscissa.Array
open Chord.C90.ZWords Chord.Validation

variable {h : ℕ} {c : FieldCtx h} {F D : Point} {f d : Pair h}
variable {qs hits : List ℕ}

def applyChecked (out : Option Point) (f : Point → Exit) :=
  match out with
  | none => Exit.reject
  | some P => f P

def collect (k : Constants c) (F : Point) :
    ℕ → List ℕ → Point → (ℕ → Bool) → Digits → Exit
  | 0, _, _, _, _ => .reject
  | fuel+1, qs, D, s, xs =>
    if zero c D.2 then .more s xs else
    if qs.length = 1 then
      if zero c D.1 then .reject else step c s xs (qs.headD 0)
    else
      let l := qs.take (qs.length / 2)
      let r := qs.drop (qs.length / 2)
      applyChecked (call k F D (product c l)) fun R =>
      resume (collect k F fuel r R s xs) fun s' ys =>
      applyChecked (call k F D (product c r)) fun L =>
      collect k F fuel l L s' ys

theorem single (c : FieldCtx h) (s : ℕ → Bool) (xs : Digits) (q : ℕ) :
    consume c [q] s xs = step c s xs q := by
  rw [consume]
  cases step c s xs q <;> rfl

variable [Fact (2*h+1).Prime]

theorem collect_exact (k : Constants c) (ef : Encodes c F f)
    (fuel : ℕ) (ed : Encodes c D d) (dgs : Degrees c qs)
    (non : 0 < qs.length) (fit : qs.prod < c.B^c.cap)
    (spec : Chord.Abscissa.collect f.1 f.2 fuel qs d = some hits)
    (s : ℕ → Bool) (xs : Digits) :
    collect k F fuel qs D s xs = consume c hits s xs := by
  induction fuel generalizing qs D d hits s xs with
  | zero =>
    have ne : qs ≠ [] := by rintro rfl; simp at non
    simp [Chord.Abscissa.collect,ne] at spec
  | succ fuel ih =>
    rw [Chord.Abscissa.collect] at spec
    rw [collect,zero_exact ed.2]
    simp only [decide_eq_true_eq]
    by_cases id : d.2 = 0
    · rw [if_pos id] at spec ⊢
      rw [← Option.some.inj spec]
      rfl
    rw [if_neg id] at spec ⊢
    by_cases unit : qs.length = 1
    · rw [if_pos (le_of_eq unit)] at spec
      rw [if_pos unit,zero_exact ed.1]
      simp only [decide_eq_true_eq]
      by_cases fail : d.1 = 0
      · simp [fail] at spec
      rw [if_neg fail] at spec ⊢
      rw [← Option.some.inj spec]
      obtain ⟨q,rfl⟩ := List.length_eq_one_iff.mp unit
      exact (single c s xs q).symm
    rw [if_neg (by omega : ¬ qs.length ≤ 1)] at spec
    rw [if_neg unit]
    let l := qs.take (qs.length/2)
    let r := qs.drop (qs.length/2)
    have dl := dgs.sub (List.take_sublist (qs.length/2) qs)
    have dr := dgs.sub (List.drop_sublist (qs.length/2) qs)
    have pl : 0 < l.length := by unfold l; rw [List.length_take]; omega
    have pr : 0 < r.length := by unfold r; rw [List.length_drop]; omega
    have fl : l.prod < c.B^c.cap :=
      lt_of_le_of_lt (dgs.less (List.take_sublist _ _)) fit
    have fr : r.prod < c.B^c.cap :=
      lt_of_le_of_lt (dgs.less (List.drop_sublist _ _)) fit
    obtain ⟨right,cr,rest⟩ := Option.bind_eq_some.mp spec
    obtain ⟨first,r1,rest⟩ := Option.bind_eq_some.mp rest
    obtain ⟨left,cl,rest⟩ := Option.bind_eq_some.mp rest
    obtain ⟨second,r2,last⟩ := Option.bind_eq_some.mp rest
    obtain ⟨R,ar,er⟩ := call_output k ef ed (product_exact dl fl) cr
    obtain ⟨L,al,el⟩ := call_output k ef ed (product_exact dr fr) cl
    have rh := ih er dr pr fr r1 s xs
    have lh := ih el dl pl fl r2
    rw [← Option.some.inj last,consume_append]
    rw [ar]
    dsimp only [applyChecked]
    rw [rh]
    apply congrArg (resume _)
    funext s' ys
    rw [al]
    exact lh s' ys

#print axioms single
#print axioms collect_exact
end Chord.Abscissa.Array
