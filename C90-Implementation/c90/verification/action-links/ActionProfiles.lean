import ActionEnd

/-! The three generated degree lists and all three supported limb/word
    configurations. The quantifiers range over arbitrary well-bounded
    signed exponent vectors and correctly sized digest outputs. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords Chord.C90.Schedule

variable {h bits visits chunks : ℕ} {c : FieldCtx h} {qs : List ℕ}

def Guarantee (c : FieldCtx h) [Fact (2*h+1).Prime] (qs : List ℕ) (bits : ℕ) : Prop :=
  ∀ {Γ : Type} [AddCommGroup Γ] (degree : Fin qs.length → Γ) (feed : Feed bits)
    {A : Digits} {v : ℕ} {st : State Γ qs.length},
    Words c A v → v < 2*h+1 → InRange st →
    let b := actual c qs feed (A.take c.n) st.2
    let ps := history c qs feed (A.take c.n) st.2
    ∃ out, action c qs feed A st.2 = some out ∧
      Verified c degree st b (Projective.run degree bits (invBits c) ps (decode c v) st) out

structure Deployed (c : FieldCtx h) (qs : List ℕ) (bits visits chunks : ℕ) : Prop where
  context : Context c qs bits
  count : (schedule qs.length).flatten.length = visits
  batches : (schedule qs.length).length = chunks
  result : letI : Fact (2*h+1).Prime := ⟨context.profile.prime⟩
           Guarantee c qs bits

theorem deploy (u : ULong c) (cert : Supported qs c bits) (large : 4 ≤ bits)
    (work : tally qs.length = (visits,chunks)) : Deployed c qs bits visits chunks := by
  have ctx := parameters u cert large
  have sz := costs qs.length
  rw [work] at sz
  refine ⟨ctx,sz.1,sz.2,?_⟩
  letI : Fact (2*h+1).Prime := ⟨ctx.profile.prime⟩
  intro Γ grp degree feed A v st w lt rng
  exact ch_act_exact ctx degree feed w lt rng

theorem counts128 : tally (generated 379 701).length = (1566,110) := by
  rw [generated128]
  exact counts.1

theorem counts192 : tally (generated 569 607).length = (2088,128) := by
  rw [generated192]
  exact counts.2.1

theorem counts256 : tally (generated 739 911).length = (2574,146) := by
  rw [generated256]
  exact counts.2.2

theorem action128 :
    Deployed (contextOf widths.1 profile128_32) (generated 379 701) 520 1566 110 :=
  deploy (Or.inr rfl) native128 (by decide) counts128

theorem action192 :
    Deployed (contextOf widths.1 profile192_32) (generated 569 607) 777 2088 128 :=
  deploy (Or.inr rfl) native192 (by decide) counts192

theorem action256 :
    Deployed (contextOf widths.1 profile256_32) (generated 739 911) 1030 2574 146 :=
  deploy (Or.inr rfl) native256 (by decide) counts256

theorem shortAction128 :
    Deployed (contextOf widths.2.1 profile128_16) (generated 379 701) 520 1566 110 :=
  deploy (Or.inl rfl) short128 (by decide) counts128

theorem shortAction192 :
    Deployed (contextOf widths.2.1 profile192_16) (generated 569 607) 777 2088 128 :=
  deploy (Or.inl rfl) short192 (by decide) counts192

theorem shortAction256 :
    Deployed (contextOf widths.2.1 profile256_16) (generated 739 911) 1030 2574 146 :=
  deploy (Or.inl rfl) short256 (by decide) counts256

theorem smallAction128 :
    Deployed (contextOf widths.2.2 profile128_16) (generated 379 701) 520 1566 110 :=
  deploy (Or.inr rfl) small64_128 (by decide) counts128

theorem smallAction192 :
    Deployed (contextOf widths.2.2 profile192_16) (generated 569 607) 777 2088 128 :=
  deploy (Or.inr rfl) small64_192 (by decide) counts192

theorem smallAction256 :
    Deployed (contextOf widths.2.2 profile256_16) (generated 739 911) 1030 2574 146 :=
  deploy (Or.inr rfl) small64_256 (by decide) counts256

#print axioms deploy
#print axioms counts128
#print axioms counts192
#print axioms counts256
#print axioms action128
#print axioms action192
#print axioms action256
#print axioms shortAction128
#print axioms shortAction192
#print axioms shortAction256
#print axioms smallAction128
#print axioms smallAction192
#print axioms smallAction256
end Chord.ActionLinks
