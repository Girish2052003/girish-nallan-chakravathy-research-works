import Memory
import Scalar

/-! Schoolbook 2N-digit multiplication in ch_bound. The inner loop starts
    at offset i and writes one carry at i+N. The induction keeps the i
    completed low limbs, an N-limb window, and an untouched suffix. -/
namespace Chord.C90.Limbs
open Chord.C90.Montgomery

def squareLoop (U B : Nat) (ys : List Nat) : List Nat → List Nat → Nat → List Nat
  | [], buf, _ => buf
  | x::xs, buf, i =>
    let r := firstLoop U B x ys buf i 0
    squareLoop U B ys xs (r.1.set (i+ys.length) (r.2%B)) (i+1)

def square (U B : Nat) (xs : List Nat) :=
  squareLoop U B xs xs (List.replicate (2*xs.length) 0) 0

def productRows (U B : Nat) (ys : List Nat) : List Nat → List Nat → List Nat
  | [], ds => ds
  | x::xs, ds =>
    let r := row U B x ys ds 0
    let window := r.1 ++ [r.2%B]
    window.headD 0 :: productRows U B ys xs window.tail

variable {U B x carry : Nat} {xs ys ds : List Nat}

theorem first_window (pre tail : List Nat) (eq : ds.length=ys.length) :
    firstLoop U B x ys (pre ++ (ds ++ tail)) pre.length carry =
      (pre ++ ((row U B x ys ds carry).1 ++ tail), (row U B x ys ds carry).2) := by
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
      simpa only [firstLoop, List.cons_append, cursor, replace, row, z] using step

theorem square_frame (pre tail : List Nat) (len : tail.length=xs.length)
    (eq : ds.length=ys.length) :
    squareLoop U B ys xs (pre ++ (ds ++ tail)) pre.length =
      pre ++ productRows U B ys xs ds := by
  induction xs generalizing ds pre tail with
  | nil =>
    have : tail=[] := by simpa using len
    subst tail
    simp [squareLoop,productRows]
  | cons x xs ih =>
    cases tail with
    | nil => simp at len
    | cons d tail =>
      simp only [List.length_cons, Nat.succ.injEq] at len
      let r := row U B x ys ds 0
      let w := r.1 ++ [r.2%B]
      have rl : r.1.length = ys.length := row_length eq
      have wl : w.length = ys.length+1 := by simp [w,rl]
      have tl : w.tail.length = ys.length := by simp [wl]
      have view : w = w.headD 0 :: w.tail := by
        cases hh : w with
        | nil => simp [hh] at wl
        | cons a as => rfl
      have step := ih (pre ++ [w.headD 0]) tail len tl
      simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
      rw [squareLoop, first_window _ _ eq, productRows]
      change squareLoop U B ys xs
          ((pre ++ (r.1 ++ d::tail)).set (pre.length+ys.length) (r.2%B)) (pre.length+1) =
        pre ++ w.headD 0 :: productRows U B ys xs w.tail
      have repl : (pre ++ (r.1 ++ d::tail)).set (pre.length+ys.length) (r.2%B) =
          pre ++ w.headD 0 :: (w.tail ++ tail) := by
        rw [← List.append_assoc, ← rl, ← List.length_append, replace]
        change (pre ++ r.1) ++ (r.2%B)::tail = _
        rw [List.append_assoc]
        have split : r.1 ++ (r.2%B)::tail = w ++ tail := by simp [w]
        rw [split]
        conv => lhs; rhs; lhs; rw [view]
        rfl
      rw [repl]
      exact step

theorem rows_product (hu : B*B≤U) (hx : good B xs) (hy : good B ys)
    (hd : good B ds) (len : ds.length = ys.length) :
    let r := productRows U B ys xs ds
    r.length = xs.length + ys.length ∧ good B r ∧
    number B r = number B xs * number B ys + number B ds := by
  induction xs generalizing ds with
  | nil => simp [productRows,number,hd,len]
  | cons x xs ih =>
    simp only [good,List.forall_mem_cons] at hx
    let r := row U B x ys ds 0
    let w := r.1 ++ [r.2%B]
    have work := row_exact hu hx.1 (show 0<B by omega) hy hd len
    have rl : r.1.length = ys.length := work.1
    have hi : r.2 < B := work.2.2.1
    have wl : w.length = ys.length+1 := by simp [w,rl]
    have wg : good B w := by
      intro d mem
      rcases List.mem_append.mp mem with e|e
      · exact work.2.1 d e
      · rw [List.mem_singleton.mp e, Nat.mod_eq_of_lt hi]
        exact hi
    have val : number B w = x*number B ys+number B ds := by
      unfold w
      rw [last_digit,rl,Nat.mod_eq_of_lt hi]
      exact work.2.2.2
    have view : w = w.headD 0 :: w.tail := by
      cases hh : w with
      | nil => simp [hh] at wl
      | cons a as => rfl
    have head : w.headD 0 < B ∧ good B w.tail := by
      rw [view] at wg
      simpa only [good,List.forall_mem_cons] using wg
    have lift : w.headD 0+B*number B w.tail = x*number B ys+number B ds := by
      conv at val => lhs; arg 2; rw [view]
      exact val
    have tail := ih hx.2 head.2 (by simp [wl])
    change (w.headD 0 :: productRows U B ys xs w.tail).length = _ ∧
      good B (w.headD 0 :: productRows U B ys xs w.tail) ∧
      number B (w.headD 0 :: productRows U B ys xs w.tail) = _
    refine ⟨by simp [tail.1, Nat.succ_add], ?_, ?_⟩
    · simp only [good,List.forall_mem_cons]
      exact ⟨head.1,tail.2.1⟩
    · rw [number,tail.2.2,number,Nat.add_mul,Nat.mul_add B,Nat.mul_assoc B]
      omega

theorem square_exact (hu : B*B≤U) (hb : 0<B) (hx : good B xs) :
    let r := square U B xs
    r.length = 2*xs.length ∧ good B r ∧ number B r = number B xs * number B xs := by
  let z := List.replicate xs.length 0
  have zg : good B z := by
    intro d mem
    rw [(List.mem_replicate.mp mem).2]
    exact hb
  have zero : ∀ n : Nat, number B (List.replicate n 0) = 0 := by
    intro n
    induction n with
    | zero => rfl
    | succ m ih => simp [List.replicate_succ,number,ih]
  have len : z.length = xs.length := List.length_replicate ..
  have frame := square_frame (U:=U) (B:=B) [] z len len
  simp only [List.nil_append,List.length_nil] at frame
  have rows := rows_product hu hx hx zg len
  have split : ∀ n : Nat, List.replicate (n+xs.length) 0 = List.replicate n 0 ++ z := by
    intro n
    induction n with
    | zero => simp [z]
    | succ k ih => rw [Nat.succ_add,List.replicate_succ,List.replicate_succ,ih]; rfl
  dsimp only [square]
  rw [Nat.two_mul,split,frame]
  exact ⟨rows.1,rows.2.1,by simpa only [z,zero,Nat.add_zero] using rows.2.2⟩

#print axioms first_window
#print axioms square_frame
#print axioms rows_product
#print axioms square_exact
end Chord.C90.Limbs
