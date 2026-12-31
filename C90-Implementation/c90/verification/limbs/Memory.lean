import Product

/-! Indexed CIOS memory transitions. The first inner loop updates limb j.
    The second uses the old limb j but writes limb j-1. The last carry
    overwrites limb n-1. The lemmas below establish the correspondence
    with the out-of-place row semantics, including the case n = 1. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def wordAt (buf : List Nat) (i : Nat) := (buf[i]?).getD 0

def firstLoop (U B x : Nat) : List Nat → List Nat → Nat → Nat → List Nat × Nat
  | [], buf, _, carry => (buf,carry)
  | y::ys, buf, j, carry =>
    let z := accum U x y (wordAt buf j) carry
    firstLoop U B x ys (buf.set j (z%B)) (j+1) (z/B)

def secondLoop (U B m high : Nat) : List Nat → List Nat → Nat → Nat → List Nat
  | [], buf, j, carry => buf.set (j-1) (((high+carry)%U)%B)
  | p::ps, buf, j, carry =>
    let z := accum U m p (wordAt buf j) carry
    secondLoop U B m high ps (buf.set (j-1) (z%B)) (j+1) (z/B)

def inPlace (U B f x : Nat) (ps ys ts : List Nat) : List Nat :=
  let first := firstLoop U B x ys ts 0 0
  let m := multiplier U B f first.1
  let z := accum U m (wordAt ps 0) (wordAt first.1 0) 0
  secondLoop U B m first.2 ps.tail first.1 1 (z/B)

variable {U B f x high carry d old v n : Nat} {ps xs ys ds : List Nat}

theorem cursor (pre : List Nat) (d : Nat) (ds : List Nat) :
    wordAt (pre ++ d::ds) pre.length = d := by
  unfold wordAt
  induction pre <;> simp_all

theorem following (pre : List Nat) (old d : Nat) (ds : List Nat) :
    wordAt (pre ++ old::d::ds) (pre.length+1) = d := by
  unfold wordAt
  induction pre <;> simp_all

theorem replace (pre : List Nat) (d v : Nat) (ds : List Nat) :
    (pre ++ d::ds).set pre.length v = pre ++ v::ds := by
  induction pre <;> simp_all

theorem row_length (eq : ds.length=ys.length) :
    (row U B x ys ds carry).1.length = ys.length := by
  induction ys generalizing ds carry with
  | nil => simp [row]
  | cons y ys ih =>
    cases ds with
    | nil => simp at eq
    | cons d ds =>
      simp only [List.length_cons, Nat.succ.injEq] at eq
      simp [row, ih eq]

theorem first_frame (pre : List Nat) (eq : ds.length=ys.length) :
    firstLoop U B x ys (pre ++ ds) pre.length carry =
      (pre ++ (row U B x ys ds carry).1, (row U B x ys ds carry).2) := by
  induction ys generalizing ds carry pre with
  | nil =>
    have : ds=[] := by simpa using eq
    subst ds
    simp [row,firstLoop]
  | cons y ys ih =>
    cases ds with
    | nil => simp at eq
    | cons d ds =>
      simp only [List.length_cons, Nat.succ.injEq] at eq
      let z := accum U x y d carry
      have step := ih (carry:=z/B) (pre ++ [z%B]) eq
      simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
      simpa only [firstLoop, cursor, replace, row, z] using step

theorem second_frame (pre : List Nat) (old : Nat) (eq : ds.length=ys.length) :
    secondLoop U B x high ys (pre ++ old::ds) (pre.length+1) carry =
      pre ++ ((row U B x ys ds carry).1 ++ [((high + (row U B x ys ds carry).2)%U)%B]) := by
  induction ys generalizing ds carry pre old with
  | nil =>
    have : ds=[] := by simpa using eq
    subst ds
    simp [row, secondLoop, replace]
  | cons y ys ih =>
    cases ds with
    | nil => simp at eq
    | cons d ds =>
      simp only [List.length_cons, Nat.succ.injEq] at eq
      let z := accum U x y d carry
      have step := ih (carry:=z/B) (pre ++ [z%B]) d eq
      simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
      simpa only [secondLoop, following, Nat.add_sub_cancel, replace, row,
        List.cons_append, z] using step

theorem in_place_eq (pl : ps.length = n+1) (yl : ys.length = n+1)
    (dl : ds.length = n+1) :
    inPlace U B f x ps ys ds = body U B f x ps ys ds := by
  have start := first_frame (U:=U) (B:=B) (x:=x) (carry:=0) [] (dl.trans yl.symm)
  simp only [List.nil_append, List.length_nil] at start
  let r := row U B x ys ds 0
  have width : r.1.length = n+1 := (row_length (dl.trans yl.symm)).trans yl
  cases ps with
  | nil => simp at pl
  | cons p ps =>
    obtain ⟨d,dd,shape⟩ : ∃ d dd, r.1=d::dd := by
      cases h : r.1 with
      | nil => simp [h] at width
      | cons d dd => exact ⟨d,dd,rfl⟩
    rw [shape,List.length_cons,Nat.succ.injEq] at width
    simp only [List.length_cons,Nat.succ.injEq] at pl
    let m := multiplier U B f (d::dd)
    have step := second_frame (U:=U) (B:=B) (x:=m) (high:=r.2)
      (carry:=accum U m p d 0 / B) [] d (width.trans pl.symm)
    unfold inPlace body
    rw [start]
    change secondLoop U B (multiplier U B f r.1) r.2 ps r.1 1
        (accum U (multiplier U B f r.1) p (wordAt r.1 0) 0/B) =
      (row U B (multiplier U B f r.1) (p::ps) r.1 0).1.tail ++
        [((r.2+(row U B (multiplier U B f r.1) (p::ps) r.1 0).2)%U)%B]
    rw [shape]
    exact step

#print axioms cursor
#print axioms following
#print axioms replace
#print axioms row_length
#print axioms first_frame
#print axioms second_frame
#print axioms in_place_eq
end Chord.C90.Limbs
