import ArrayCollect

/-! Composition for one abscissa, including the complete order
    multiplication before the divisor-tree call. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.Montgomery Chord.C90.ZWords
open Chord.Affine Chord.Certificates Chord.Validation Chord.Abscissa.OrderLoop

variable {h : ℕ} {c : FieldCtx h} {F D : Point} {f d : Pair h}
variable {qs : List ℕ} {s : ℕ → Bool} {xs : Digits}

structure Factors (c : FieldCtx h) (qs : List ℕ) : Prop where
  primes : PrimeList qs
  digits : Degrees c qs
  shape : 4*qs.prod = 2*h+1+1

def order (c : FieldCtx h) (qs : List ℕ) := qs.foldl (scaleBy c) (padded c.cap [4])

theorem order_exact (fac : Factors c qs) :
    Chord.C90.ZWords.Words c (order c qs) (2*h+1+1) := by
  have pos := c.spec.layout.2.2.1
  have fit := c.spec.layout.2.2.2.1
  have ok : good c.B [4] := by simp [good,c.width.word]
  have z := pad_exact c.spec.layout.2.1 ok (show [4].length ≤ c.cap by simp; omega)
  have init : Chord.C90.ZWords.Words c (padded c.cap [4]) 4 :=
    ⟨z.1,z.2.1,by rw [z.2.2]; simp [number]⟩
  have room := scalar_room c
  rw [← fac.shape]
  exact scale_loop init fac.digits (by rw [fac.shape]; omega)

theorem covered_bound (fac : Factors c qs) (s : ℕ → Bool) :
    (covered qs s).prod * 4 < c.B^c.cap ∧ (missing qs s).prod < c.B^c.cap := by
  have bound : 4*qs.prod < c.B^c.cap := by rw [fac.shape]; have := scalar_room c; omega
  have l : (covered qs s).prod ≤ qs.prod := fac.digits.less (List.filter_sublist)
  have r : (missing qs s).prod ≤ qs.prod := fac.digits.less (List.filter_sublist)
  omega

def attempt (k : Constants c) (F : Point) (qs : List ℕ)
    (s : ℕ → Bool) (xs : Digits) (D : Point) :=
  applyChecked (call k F D (order c qs)) fun R =>
    if zero c R.2 then
      applyChecked (call k F D (scaleBy c xs 4)) fun Q =>
        let rest := missing qs s
        if rest = [] then .reject else collect k F rest.length rest Q s xs
    else .reject

variable [Fact (2*h+1).Prime] {A : R h}
variable {G T : Type} [AddCommGroup G] [AddCommGroup T] [DecidableEq G] [DecidableEq T]
variable {C : Chart A 1 G} {W : Chart A (-1) T} {z : G × T}

theorem attempt_exact (k : Constants c) (fac : Factors c qs) (cfg : Setup C W f.1 f.2)
    (ef : Encodes c F f) (ed : Encodes c D d) (lift : Lift C W d z)
    (wx : Chord.C90.ZWords.Words c xs (covered qs s).prod) :
    attempt k F qs s xs D =
      if (2*h+1+1) • z ≠ 0 then Exit.reject
      else if missing qs s = [] then Exit.reject
      else consume c (walk qs s z) s xs := by
  have checkOrder := lift.success cfg (Nat.succ_pos (2*h+1))
  obtain ⟨R,callR,er⟩ := call_output k ef ed (order_exact fac) checkOrder.1
  rw [attempt,callR]
  dsimp only [applyChecked]
  rw [zero_exact er.2]
  simp only [decide_eq_true_eq]
  by_cases ann : (2*h+1+1) • z = 0
  case neg =>
    rw [if_neg (mt checkOrder.2.zero_test.mp ann),if_pos ann]
  rw [if_pos (checkOrder.2.zero_test.mpr ann),if_neg (not_not.mpr ann)]
  have room := covered_bound fac s
  have scale := scale_exact wx c.width.word room.1
  rw [Nat.mul_comm _ 4] at scale
  have positive : 0 < (covered qs s).prod :=
    (fac.digits.sub List.filter_sublist).pos
  have start := lift.success cfg (Nat.mul_pos (by decide : 0<4) positive)
  obtain ⟨Q,callQ,eq⟩ := call_output k ef ed scale start.1
  rw [callQ]
  dsimp only [applyChecked]
  split
  · rfl
  next non =>
    have len : 0 < (missing qs s).length := List.length_pos_iff.mpr non
    have ts := tree_exact cfg fac.primes fac.shape s lift ann
    simp only [tree,start.1,Option.some_bind] at ts
    exact collect_exact k ef _ eq (fac.digits.sub List.filter_sublist) len room.2 ts s xs

omit [Fact (2*h+1).Prime] in
theorem consumed (fac : Factors c qs) (z : G × T)
    (wx : Chord.C90.ZWords.Words c xs (covered qs s).prod) :
    if stop (2*h+1) (covered qs s).prod (walk qs s z)
    then consume c (walk qs s z) s xs = Exit.certify
    else ∃ ys, consume c (walk qs s z) s xs = Exit.more (record qs s z) ys ∧
        Chord.C90.ZWords.Words c ys (covered qs (record qs s z)).prod := by
  have d : Degrees c (walk qs s z) :=
    fun i m => fac.digits i ((walk_exact fac.primes.1 s z i).mp m).1
  have eq := (one_step fac.primes.1 s z).prod_eq
  rw [List.prod_append] at eq
  have fit : (covered qs s).prod * (walk qs s z).prod < c.B^c.cap := by
    rw [eq]
    have := (covered_bound fac (record qs s z)).1
    omega
  have res := consume_exact wx d (fresh_hits fac.primes.1 s z) fit
  rw [eq] at res
  exact res

#print axioms order_exact
#print axioms covered_bound
#print axioms attempt_exact
#print axioms consumed
end Chord.Abscissa.Array
