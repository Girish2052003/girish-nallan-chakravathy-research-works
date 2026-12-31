import ArrayInitialization

/-! Composition for the actual field contexts and array inputs.
    The acceptance predicates below contain no supplied point orders
    or selected abscissae. The group model and Hasse bound remain
    explicit premises of the order interpretation. -/
namespace Chord.Abscissa.Array
open Chord.C90.Limbs Chord.C90.ZWords Chord.Affine Chord.Validation Chord.Certificates

variable {h : ℕ} {c : FieldCtx h} {qs : List ℕ} {bits : ℕ}

def Meaning (qs : List ℕ) (c : FieldCtx h) [Fact (2*h+1).Prime] : Prop :=
  ∀ {xs : Digits} {a : ℕ} {x : R h},
    Chord.C90.ZWords.Words c xs a → decode c a = x →
    ∀ {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
      (C : Admissible x → Chart x 1 G) (W : Admissible x → Chart x (-1) T),
      (∀ adm, Secants (C adm)) → (∀ adm, Secants (W adm)) →
      (Admissible x → Gap (Fintype.card G) (2*h+1+1) * Gap (Fintype.card G) (2*h+1+1)
        ≤ 4*(2*h+1)) →
      (Source.run (initialized c) qs xs = true ↔ a < 2*h+1 ∧ Admissible x ∧
        Fintype.card G = 2*h+1+1 ∧ Fintype.card T = 2*h+1+1)

structure Supported (qs : List ℕ) (c : FieldCtx h) (bits : ℕ) : Prop where
  numeric : Certified qs
  modulus_eq : 2*h+1=modulus qs
  size : Shape c bits
  prime : (2*h+1).Prime
  meaning : letI : Fact (2*h+1).Prime := ⟨prime⟩
            Meaning qs c

theorem link (cert : Certified qs) (e : 2*h+1=modulus qs)
    (shape : Shape c bits) : Supported qs c bits := by
  have prime : (2*h+1).Prime := e.symm ▸ cert.prime
  refine ⟨cert,e,shape,prime,?_⟩
  haveI : Fact (2*h+1).Prime := ⟨prime⟩
  intro xs a x wx eq G T _ _ _ _ C W left right hasse
  have fac := factors c e cert.numeric cert.size
  rw [Source.run_eq _ fac wx]
  exact cert.result e _ wx eq C W left right hasse

theorem accepted_encoded [Fact (2*h+1).Prime] (proof : Supported qs c bits)
    {G T : Type} [AddCommGroup G] [AddCommGroup T] [Fintype G] [Fintype T]
    {x : R h} (C : Chart x 1 G) (W : Chart x (-1) T)
    (left : Secants C) (right : Secants W)
    (hasse : Gap (Fintype.card G) (2*h+1+1) * Gap (Fintype.card G) (2*h+1+1)
      ≤ 4*(2*h+1)) :
    Source.run (initialized c) qs (padded c.cap (encodedArray c x)) = true ↔
      Admissible x ∧ Fintype.card G = 2*h+1+1 ∧ Fintype.card T = 2*h+1+1 := by
  have witness := encoded_witness c x
  have wx := words_pad (c:=c) witness.1.limbs witness.1.size rfl
  have result := proof.meaning wx (decode_unique witness) (fun _ => C) (fun _ => W)
    (fun _ => left) (fun _ => right) (fun _ => hasse)
  simpa only [witness.1.small,true_and] using result

/-- All sizes are in bits. Each certificate uses the context built
    from that layout's actual Montgomery parameters and power schedules. -/
theorem native128 :
    Supported (generated 379 701) (contextOf widths.1 profile128_32) 520 := by
  rw [generated128]
  exact link profile128 (by decide +kernel) (layout_shape (j:=519)
    (by unfold LayoutAt; decide +kernel))

theorem native192 :
    Supported (generated 569 607) (contextOf widths.1 profile192_32) 777 := by
  rw [generated192]
  exact link profile192 (by decide +kernel) (layout_shape (j:=776)
    (by unfold LayoutAt; decide +kernel))

theorem native256 :
    Supported (generated 739 911) (contextOf widths.1 profile256_32) 1030 := by
  rw [generated256]
  exact link profile256 (by decide +kernel) (layout_shape (j:=1029)
    (by unfold LayoutAt; decide +kernel))

theorem short128 :
    Supported (generated 379 701) (contextOf widths.2.1 profile128_16) 520 := by
  rw [generated128]
  exact link profile128 (by decide +kernel) (layout_shape (j:=519)
    (by unfold LayoutAt; decide +kernel))

theorem short192 :
    Supported (generated 569 607) (contextOf widths.2.1 profile192_16) 777 := by
  rw [generated192]
  exact link profile192 (by decide +kernel) (layout_shape (j:=776)
    (by unfold LayoutAt; decide +kernel))

theorem short256 :
    Supported (generated 739 911) (contextOf widths.2.1 profile256_16) 1030 := by
  rw [generated256]
  exact link profile256 (by decide +kernel) (layout_shape (j:=1029)
    (by unfold LayoutAt; decide +kernel))

theorem small64_128 :
    Supported (generated 379 701) (contextOf widths.2.2 profile128_16) 520 := by
  rw [generated128]
  exact link profile128 (by decide +kernel) (layout_shape (j:=519)
    (by unfold LayoutAt; decide +kernel))

theorem small64_192 :
    Supported (generated 569 607) (contextOf widths.2.2 profile192_16) 777 := by
  rw [generated192]
  exact link profile192 (by decide +kernel) (layout_shape (j:=776)
    (by unfold LayoutAt; decide +kernel))

theorem small64_256 :
    Supported (generated 739 911) (contextOf widths.2.2 profile256_16) 1030 := by
  rw [generated256]
  exact link profile256 (by decide +kernel) (layout_shape (j:=1029)
    (by unfold LayoutAt; decide +kernel))

#print axioms link
#print axioms accepted_encoded
#print axioms native128
#print axioms native192
#print axioms native256
#print axioms short128
#print axioms short192
#print axioms short256
#print axioms small64_128
#print axioms small64_192
#print axioms small64_256
end Chord.Abscissa.Array
