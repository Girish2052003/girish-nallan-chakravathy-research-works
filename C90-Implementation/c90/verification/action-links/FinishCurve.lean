import ActionSource

/-! Rebuild p−2 in ordinary digits, run the descending power schedule and
    recover finish_curve's status and digit result together. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
open Chord.Carriers (asNat runPow)

variable {h : ℕ} {c : FieldCtx h} {xs ys : Digits} {x y : R h}

def invBits (c : FieldCtx h) :=
  exponentBits c (isub c (padded c.cap c.ps) (scalar c 2))

theorem asNat_value (bits : List Bool) (x : ℕ) :
    asNat bits x = value x bits := by
  induction bits generalizing x with
  | nil => rfl
  | cons b bits ih =>
    rw [asNat,List.foldl_cons,← asNat,ih,Nat.mul_comm 2 x]
    cases b <;> simp [value]

theorem inv_schedule (c : FieldCtx h) : asNat (invBits c) 0 = 2*h+1-2 := by
  have ps := words_pad (c:=c) c.hp c.len c.pm
  have sm := scalar_exact (c:=c) (lt_trans (by decide : 2<4) c.width.word)
  have ex := words_sub ps sm c.spec.prime.1
  rw [asNat_value,invBits]
  exact exponent_bits ex

theorem pow_exact (a : Represents c xs x) (t : Represents c ys y) (bits : List Bool) :
    Represents c (digitPower c.U c.B c.f c.ps xs bits ys) (runPow x bits y) := by
  induction bits generalizing ys y with
  | nil => exact t
  | cons b bits ih =>
    have sq := square_exact t
    cases b
    · exact ih sq
    · exact ih (encoded_mul sq a)

def finishCurve (k : Constants c) (F : Point) :=
  let inv := digitPower c.U c.B c.f c.ps F.2 (invBits c) k.unit
  (Source.finish k inv F.1,!(zero c F.2))

theorem normalize_words (k : Constants c) (ex : Represents c xs x) (ey : Represents c ys y) :
    Represents c (Source.finish k xs ys) (Extracted.finish_curve y 0 (fun _ => x)) := by
  have prod := encoded_mul ex ey
  have twice := encoded_add prod prod
  exact encoded_sub (encoded_add twice twice) (two_exact k)

variable [Fact (2*h+1).Prime] {F : Point} {f : Pair h}

theorem finish_exact (k : Constants c) (ef : Encodes c F f) :
    Represents c (finishCurve k F).1 (Projective.normalize f (invBits c)) ∧
    (finishCurve k F).2 = decide (f.2 ≠ 0) := by
  have inv := pow_exact ef.2 (unit_exact k) (invBits c)
  simp only [finishCurve,Projective.normalize]
  exact ⟨normalize_words k inv ef.1,by simp [zero_exact ef.2]⟩

theorem finish_ratio (k : Constants c) (ef : Encodes c F f) (nz : f.2 ≠ 0) :
    let a := Projective.normalize f (invBits c)
    (finishCurve k F).2 = true ∧ Represents c (finishCurve k F).1 a ∧
      Projective.ratio a f.1 f.2 := by
  have term := finish_exact k ef
  have inv := Carriers.runPow_spec f.2 (invBits c) 0
  rw [pow_zero,inv_schedule] at inv
  have eq : f.2*runPow f.2 (invBits c) 1 = 1 := by rw [inv,Carriers.inv_power _ nz]
  refine ⟨term.2.trans (decide_eq_true nz),term.1,nz,?_⟩
  calc
    _ = 4*f.1 * (f.2*runPow f.2 (invBits c) 1) := by rw [eq,mul_one]
    _ = _ := by unfold Projective.normalize Extracted.finish_curve; ring

#print axioms normalize_words
#print axioms asNat_value
#print axioms inv_schedule
#print axioms pow_exact
#print axioms finish_exact
#print axioms finish_ratio
end Chord.ActionLinks
