import ActionSource

/-! Digit-level refinement of the kernel loop. No nondegeneracy premise is
    needed to reason about the discarded values of dummy quotients. -/
namespace Chord.ActionLinks
open Chord.Abscissa.Array Chord.C90.ZWords
open Chord.Projective (Frame minusProd plusProd transport accumulate num den)
open Source (Triple)

variable {h : ℕ} [Fact (2*h+1).Prime] {c : FieldCtx h} {t b z : R h} {T B Z : Digits}

theorem power_exact (ht : Represents c T t) (hb : Represents c B b) (ell : ℕ) :
    Represents c (Source.powerLoop c T B ell) (Projective.powerLoop t b ell) := by
  induction ell using Nat.strong_induction_on generalizing T t B b with
  | h ell ih =>
    rw [Source.powerLoop,Projective.powerLoop]
    by_cases zero : ell = 0
    · simpa only [dif_pos zero] using ht
    rw [dif_neg zero,dif_neg zero]
    dsimp only
    apply ih _ (show ell/2 < ell by omega)
    · split
      · exact encoded_mul ht hb
      · exact ht
    · split
      · exact hb
      · exact square_exact hb

theorem term_exact (hb : Represents c B b) (hz : Represents c Z z) (ell : ℕ) :
    Represents c (Source.ratioTerm c B ell Z) (Projective.term b ell z) :=
  power_exact (square_exact (square_exact (square_exact hz))) hb ell

variable {F D L R B P N : Point} {f d l r b p : Pair h}
variable {ps : List (Pair h)} {A : Triple}

theorem update_exact (ef : Encodes c F f) (ed : Encodes c D d) (ell : ℕ) :
    Encodes c (Source.update c F ell D) (Projective.update f ell d.1 d.2) := by
  have n := term_exact ef.1 ed.2 ell
  have m := term_exact (encoded_sub ef.1 ef.2) ed.1 ell
  exact ⟨n, encoded_sub n m⟩

def Tracks (c : FieldCtx h) (A : Triple) (l r : Pair h) (ps : List (Pair h)) :=
  Encodes c A.f (minusProd ps,plusProd ps) ∧
  Encodes c A.left (accumulate ps (num l),accumulate ps (den l)) ∧
  Encodes c A.right (accumulate ps (num r),accumulate ps (den r))

theorem start_products (k : Constants c) (l r : Pair h) :
    Tracks c (Source.initial k) l r [] :=
  ⟨⟨unit_exact k,unit_exact k⟩,⟨unit_exact k,unit_exact k⟩,⟨unit_exact k,unit_exact k⟩⟩

theorem append_product (ps : List (Pair h)) (p : Pair h) (g : Pair h → Chord.R h) :
    accumulate (ps ++ [p]) g = accumulate ps g * g p := by
  rw [accumulate,List.foldl_append]
  rfl

theorem combine_exact (ep : Encodes c P p) (e : Encodes c D (minusProd ps,plusProd ps)) :
    Encodes c (Source.combine c D (Source.factors c P))
      (minusProd (ps++[p]),plusProd (ps++[p])) := by
  rw [Projective.minusProd,Projective.plusProd,append_product,append_product]
  exact ⟨encoded_mul e.1 (encoded_sub ep.1 ep.2), encoded_mul e.2 (encoded_add ep.1 ep.2)⟩

theorem extend_exact (ep : Encodes c P p) (el : Encodes c L l)
    (e : Encodes c N (accumulate ps (num l),accumulate ps (den l))) :
    Encodes c (Source.extend c N (Source.inputs c L) (Source.factors c P))
      (accumulate (ps++[p]) (num l),accumulate (ps++[p]) (den l)) := by
  rw [append_product,append_product]
  have x := encoded_mul (encoded_add el.1 el.2) (encoded_sub ep.1 ep.2)
  have y := encoded_mul (encoded_sub el.1 el.2) (encoded_add ep.1 ep.2)
  exact ⟨encoded_mul e.1 (encoded_add x y),encoded_mul e.2 (encoded_sub x y)⟩

theorem push_exact (ep : Encodes c P p) (el : Encodes c L l) (er : Encodes c R r)
    (e : Tracks c A l r ps) :
    Tracks c (Source.push c (Source.inputs c L) (Source.inputs c R) P A) l r (ps++[p]) :=
  ⟨combine_exact ep e.1,extend_exact ep el e.2.1,extend_exact ep er e.2.2⟩

theorem more_exact (eb : Encodes c B b) (el : Encodes c L l)
    (er : Encodes c R r) (ed : Encodes c D d) (ep : Encodes c P p)
    (e : Tracks c A l r ps) (n : ℕ) :
    Tracks c (Source.more c (Source.inputs c L) (Source.inputs c R) B n D P A) l r
      (ps ++ Projective.more f b d p n) := by
  induction n generalizing D d P p A ps with
  | zero => simpa only [Source.more,Projective.more,List.append_nil] using e
  | succ n ih =>
    have step := push_exact ep el er e
    rw [Source.more, Projective.more]
    by_cases last : n = 0
    · subst n
      exact step
    simp only [if_neg last]
    have next := differential_exact ed ep eb
    rw [Chord.Abscissa.Array.Source.sum_eq]
    simpa only [List.append_assoc,List.singleton_append] using ih ep next step

theorem products_exact (k : Constants c) (ef : Encodes c F f) (eb : Encodes c B b)
    (el : Encodes c L l) (er : Encodes c R r) (ell : ℕ) :
    Tracks c (Source.products k F B L R ell) l r (Projective.kernelList f b ell) := by
  rw [Source.products,Projective.kernelList]
  dsimp only
  cases (ell-1)/2 with
  | zero => exact start_products k l r
  | succ n =>
    have init := push_exact eb el er (start_products k l r)
    by_cases last : n = 0
    · subst n
      exact init
    simp only [if_neg last, Chord.Abscissa.Array.Source.double_eq]
    exact more_exact eb el er eb (twice_exact ef eb) init n

theorem image_exact (el : Encodes c L l)
    (e : Encodes c N (accumulate ps (num l),accumulate ps (den l))) :
    Encodes c (Source.image c L N) (transport ps l) :=
  ⟨encoded_mul el.1 (square_exact e.1),encoded_mul el.2 (square_exact e.2)⟩

def Models (c : FieldCtx h) (A : Triple) (s : Frame (Chord.R h)) :=
  Encodes c A.f s.f ∧ Encodes c A.left s.left ∧ Encodes c A.right s.right

def transformed (f b l r : Pair h) (ell : ℕ) : Frame (Chord.R h) :=
  let ps := Projective.kernelList f b ell
  ⟨Projective.update f ell (minusProd ps) (plusProd ps),transport ps l,transport ps r⟩

/-- All six projective coordinates, including the case of unused kernels.
    For C, the caller supplies ell > 0 so that ell-1 does not wrap. -/
theorem quotient_exact (k : Constants c) (ef : Encodes c F f) (eb : Encodes c B b)
    (el : Encodes c L l) (er : Encodes c R r) (ell : ℕ) :
    Models c (Source.quotient k F B L R ell) (transformed f b l r ell) := by
  have e := products_exact k ef eb el er ell
  exact ⟨update_exact ef e.1 ell,image_exact el e.2.1,image_exact er e.2.2⟩

#print axioms power_exact
#print axioms term_exact
#print axioms update_exact
#print axioms start_products
#print axioms append_product
#print axioms combine_exact
#print axioms extend_exact
#print axioms push_exact
#print axioms more_exact
#print axioms products_exact
#print axioms image_exact
#print axioms quotient_exact
end Chord.ActionLinks
