/- Generated from action.c with source.py. Digit call expressions use the
    parsed operands. Control recursion is the reviewed loop translation. -/
import ActionWords

namespace Chord.ActionLinks.Source
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords
variable {h : ℕ} {c : FieldCtx h}

def seedPower (c : FieldCtx h) (prod : Digits) :=
  let w0 := square c prod
  let w1 := square c w0
  let w2 := square c w1
  w2

def powerLoop (c : FieldCtx h) (t b : Digits) (ell : ℕ) : Digits :=
  if _hz : ell = 0 then t else
    let u := if ell % 2 = 1 then mul c t b else t
    let k := ell / 2
    powerLoop c u (if k = 0 then b else square c b) k
termination_by ell
decreasing_by omega

def ratioTerm (c : FieldCtx h) (b : Digits) (ell : ℕ) (prod : Digits) :=
  powerLoop c (seedPower c prod) b ell

def inputs (c : FieldCtx h) (P : Point) :=
  let w0 := add c P.1 P.2
  let w1 := sub c P.1 P.2
  (w0, w1)

def factors (c : FieldCtx h) (P : Point) :=
  let w0 := sub c P.1 P.2
  let w1 := add c P.1 P.2
  (w0, w1)

def combine (c : FieldCtx h) (D M : Point) :=
  let w0 := mul c D.1 M.1
  let w1 := mul c D.2 M.2
  (w0, w1)

def extend (c : FieldCtx h) (N U M : Point) :=
  let w0 := mul c U.1 M.1
  let w1 := mul c U.2 M.2
  let w2 := add c w0 w1
  let w3 := mul c N.1 w2
  let w4 := sub c w0 w1
  let w5 := mul c N.2 w4
  (w3, w5)

def update (c : FieldCtx h) (F : Point) (ell : ℕ) (D : Point) :=
  let w0 := sub c F.1 F.2
  let w1 := ratioTerm c w0 ell D.1
  let w2 := ratioTerm c F.1 ell D.2
  let w3 := sub c w2 w1
  (w2, w3)

def image (c : FieldCtx h) (P N : Point) :=
  let w0 := square c N.1
  let w1 := square c N.2
  let w2 := mul c P.1 w0
  let w3 := mul c P.2 w1
  (w2, w3)

structure Triple where
  f : Point
  left : Point
  right : Point

def initial (k : Constants c) : Triple :=
  let pair := (k.unit,k.unit)
  ⟨pair,pair,pair⟩

def push (c : FieldCtx h) (U V P : Point) (A : Triple) : Triple :=
  let M := factors c P
  ⟨combine c A.f M, extend c A.left U M, extend c A.right V M⟩

/-- Process the remaining visits beginning at i ≥ 2. At i=last no next
    point is computed. The accumulator receives both image products. -/
def more (c : FieldCtx h) (U V B : Point) : ℕ → Point → Point → Triple → Triple
  | 0, _, _, A => A
  | n+1, prev, cur, A =>
    let T := push c U V cur A
    if n = 0 then T else
      more c U V B n cur (Chord.Abscissa.Array.Source.sum c prev cur B) T

def products (k : Constants c) (F B L R : Point) (ell : ℕ) : Triple :=
  let U := inputs c L
  let V := inputs c R
  match (ell-1)/2 with
  | 0 => initial k
  | n+1 =>
    let T := push c U V B (initial k)
    if n = 0 then T else
      more c U V B n B (Chord.Abscissa.Array.Source.double c F B) T

def quotient (k : Constants c) (F B L R : Point) (ell : ℕ) : Triple :=
  let A := products k F B L R ell
  ⟨update c F ell A.f, image c L A.left, image c R A.right⟩

def choose (c : FieldCtx h) (P Q : Point) (b : Bool) :=
  let w0 := pick c P.1 Q.1 b
  let w1 := pick c P.2 Q.2 b
  (w0, w1)

def used (c : FieldCtx h) (e : ℤ) (B F : Point) :=
  (((decide (e ≠ 0) && !(zero c B.2)) && !(zero c B.1)) && !(zero c F.2))

def chooseCurve (c : FieldCtx h) (F G : Point) (b : Bool) :=
  let w0 := pick c F.1 G.1 b
  let w1 := pick c F.2 G.2 b
  (w0, w1)

def chooseImage (c : FieldCtx h) (P Q : Point) (b : Bool) :=
  let w0 := pick c P.1 Q.1 b
  let w1 := pick c P.2 Q.2 b
  (w0, w1)

def primary (k : Constants c) (a r : Digits) :=
  let w0 := square c r
  let w1 := sub c w0 k.unit
  let w2 := pick c a r (zero c a)
  let w3 := pick c w1 k.unit (zero c a)
  (w2, w3)

def secondary (c : FieldCtx h) (a : Digits) (P : Point) :=
  let w0 := mul c a P.2
  let w1 := add c w0 P.1
  let w2 := sub c (cleared c) w1
  (w1, w2)

def rhs (c : FieldCtx h) (u : Digits) (P : Point) :=
  let w0 := mul c u P.1
  let w1 := square c P.2
  let w2 := add c w0 w1
  let w3 := mul c w2 P.1
  let w4 := mul c w3 P.2
  w4

def exchange (c : FieldCtx h) (x y : Digits) (b : Bool) :=
  let w0 := pick c x y b
  let w1 := pick c y x b
  (w0, w1)

def finish (k : Constants c) (inv n : Digits) :=
  let w0 := mul c inv n
  let w1 := add c w0 w0
  let w2 := add c w1 w1
  let w3 := sub c w2 (two k)
  w3

end Chord.ActionLinks.Source
