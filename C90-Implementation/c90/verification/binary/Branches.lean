import Sampling

/-! Local value refinements for the two unresolved branch sequences.
    Operand placement, the memory and helper contracts, and the x86-64 ABI
    remain explicit external obligations. -/
namespace Chord.C90.Binary
open Control Control.Sampling

abbrev Word := BitVec 32

/-- Unsigned borrow from CMP's subtraction, observed by JB. -/
def carry (x y : Word) : Bool :=
  decide (x.toNat + 2^32 - y.toNat < 2^32)

theorem carry_iff (x y : Word) : carry x y = true ↔ x.toNat < y.toNat := by
  rw [carry,decide_eq_true_eq]
  omega

def jb (eax : Word) (head : Octet) : Bool :=
  carry (eax >>> 1) (head.setWidth 32)

theorem shr_one (eax : Word) : (eax >>> 1).toNat = eax.toNat / 2 := by
  rw [BitVec.toNat_ushiftRight,Nat.shiftRight_eq_div_pow]

theorem jb_iff (eax : Word) (head : Octet) :
    jb eax head = true ↔ eax.toNat / 2 < head.toNat := by
  have bound : head.toNat < 256 := head.isLt
  rw [jb,carry_iff,shr_one,BitVec.toNat_setWidth,Nat.mod_eq_of_lt (by omega)]

/-- Both counters start positive and at most 256. SUB by one cannot wrap
    before the loop tests the zero flag. -/
theorem counter_step (k : Nat) (room : k < 256) :
    let next := BitVec.ofNat 32 (k+1) - 1#32
    next.toNat = k ∧ (next = 0#32 ↔ k = 0) := by
  have one : (1#32).toNat = 1 := rfl
  have digit : (BitVec.ofNat 32 (k+1)).toNat = k+1 := by
    rw [BitVec.toNat_ofNat, Nat.mod_eq_of_lt (by omega)]
  have le : 1#32 ≤ BitVec.ofNat 32 (k+1) := by
    rw [BitVec.le_def, one, digit]
    omega
  have e : (BitVec.ofNat 32 (k+1) - 1#32).toNat = k := by
    rw [BitVec.toNat_sub_of_le le, digit, one, Nat.add_sub_cancel]
  refine ⟨e,?_,?_⟩
  · intro z
    rw [z] at e
    exact e.symm
  · intro z
    exact BitVec.eq_of_toNat_eq (e.trans z)

def prependTrace (r : List Bool × Word) := (false :: true :: r.1, r.2)

theorem prepend_val (r : List Bool × Word) : (prependTrace r).2.toNat = r.2.toNat := rfl

/-- One step records JB and, on fallthrough, JNE after the counter decrement.
    R8D holds the pre-shift mask on either exit. The counter starts at nine. -/
def loop (head : Octet) : Nat → Word → List Bool × Word
  | 0, eax => ([],eax)
  | k+1, eax =>
    if jb eax head then ([true],eax)
    else if k = 0 then ([false,false],eax)
    else prependTrace (loop head k (eax >>> 1))

private theorem stopped (h x : Nat) (stop : x/2 < h ∨ x=0) :
    x = topMask h x := by
  rw [topMask,if_neg (by omega)]

private theorem continueLoop (h x : Nat) (go : ¬ x/2 < h) :
    topMask h (x/2) = topMask h x := by
  by_cases z : x=0
  · rw [z]
  · conv => rhs; rw [topMask,if_pos (by omega)]

private theorem one_left (h : Octet) (eax : Word) (room : eax.toNat < 2^0) :
    (loop h 1 eax).2.toNat = topMask h.toNat eax.toNat := by
  have e : eax.toNat = 0 := by simp at room; omega
  have result := stopped h.toNat eax.toNat (Or.inr e)
  rw [loop]
  split <;> exact result

private theorem next (h : Octet) (k : Nat) (eax : Word)
    (step : jb eax h ≠ true) :
    (loop h (k+2) eax).2.toNat =
      (loop h (k+1) (eax >>> 1)).2.toNat := by
  conv => lhs; rw [loop, if_neg step, if_neg (Nat.succ_ne_zero k), prepend_val]

theorem loop_refines (head : Octet) (k : Nat) (eax : Word)
    (room : eax.toNat < 2^k) :
    (loop head (k+1) eax).2.toNat = topMask head.toNat eax.toNat := by
  induction k generalizing eax with
  | zero => exact one_left head eax room
  | succ k ih =>
    by_cases h : jb eax head = true
    · rw [loop, if_pos h]
      exact stopped head.toNat eax.toNat (Or.inl ((jb_iff eax head).mp h))
    · have r : (eax >>> 1).toNat < 2^k := by
        rw [shr_one]
        rw [Nat.pow_succ] at room
        omega
      rw [next head k eax h, ih _ r, shr_one]
      exact continueLoop _ _ (mt (jb_iff eax head).mpr h)

def maskSlice (head : Octet) := loop head 9 255#32

theorem mask_exact (head : Octet) :
    (maskSlice head).2.toNat = topMask head.toNat 255 :=
  loop_refines head 8 255#32 (by decide)

theorem fixed_value {a b : List Octet} (len : a.length = b.length)
    (eq : value a = value b) : a = b := by
  induction a generalizing b with
  | nil => cases b <;> simp_all
  | cons x xs ih =>
    cases b with
    | nil => simp at len
    | cons y ys =>
      have hx : x.toNat < 256 := x.isLt
      have hy : y.toNat < 256 := y.isLt
      rw [value,value] at eq
      have same : x = y := BitVec.eq_of_toNat_eq (by omega)
      have rest : value xs = value ys := by omega
      rw [same, ih (by simpa using len) rest]

theorem fixed_bytes {n : Nat} (a b : Bytes n) (eq : bigEndian a = bigEndian b) : a = b := by
  have t : (List.ofFn a).reverse = (List.ofFn b).reverse :=
    fixed_value (by simp) eq
  have h : List.ofFn a = List.ofFn b := by simpa using congrArg List.reverse t
  funext i
  have hit := congrArg (fun l : List Octet => l[i.val]?) h
  simpa [List.getElem?_eq_getElem,i.isLt] using hit

/-- Same profile bound in both runs, in the supplied fixed-width buffers.
    No assumption about the later random bytes is needed here. -/
theorem mask_trace {n : Nat} (boundA boundB : Bytes (n+1)) (B : Nat)
    (a : bigEndian boundA = B^2) (b : bigEndian boundB = B^2) :
    maskSlice (boundA 0) = maskSlice (boundB 0) := by
  rw [fixed_bytes boundA boundB (a.trans b.symm)]

/-- EAX on return from draw_message. -/
def drawCode {m : Nat} : Option (Bool × Bytes m) → Word
  | none => 0xfffffffe#32
  | some (found,_) => if found then 1#32 else 0#32

/-- ZF from CMP EAX,0xfffffffe, observed by JE. -/
def je (eax : Word) := (eax - 0xfffffffe#32 == 0#32)

theorem je_exact {m : Nat} (r : Option (Bool × Bytes m)) :
    je (drawCode r) = r.isNone := by
  cases r with
  | none => change je 0xfffffffe#32 = true; decide +kernel
  | some pair =>
    obtain ⟨b,v⟩ := pair
    cases b <;> rfl

theorem rng_test {m : Nat} (xs : Draws m) (eax : Word)
    (returns : eax = drawCode (draws xs false (zero m))) :
    je eax = xs.any Option.isNone := by
  rw [returns, je_exact, draws_exact]
  cases h : xs.any Option.isNone <;> rfl

theorem rng_trace {m : Nat} (a b : Tapes m) (x y : Word)
    (first : x = drawCode (draws (List.ofFn a) false (zero m)))
    (second : y = drawCode (draws (List.ofFn b) false (zero m)))
    (publicStatus : (List.ofFn a).any Option.isNone = (List.ofFn b).any Option.isNone) :
    je x = je y := by
  rw [rng_test _ _ first,rng_test _ _ second,publicStatus]

/-- R12D accumulates the OR of the one-bit below results. Provider
    failure selects the immediate −2 before the function epilogue. -/
def wordBit (b : Bool) : Word := if b then 1#32 else 0#32

def returnLoop {m : Nat} : Draws m → Word → Word
  | [], found => found
  | none :: _, _ => 0xfffffffe#32
  | some d :: rest, found => returnLoop rest (found ||| wordBit d.below)

theorem wordBit_or (a b : Bool) :
    (wordBit a ||| wordBit b) = wordBit (a || b) := by
  cases a <;> cases b <;> rfl

theorem returnLoop_refines {m : Nat} (xs : Draws m) (found : Bool) (chosen : Bytes m) :
    returnLoop xs (wordBit found) = drawCode (draws xs found chosen) := by
  induction xs generalizing found chosen with
  | nil => rfl
  | cons d rest ih =>
    cases d with
    | none => rfl
    | some row =>
      rw [returnLoop,wordBit_or,draws]
      exact ih _ _

theorem comparison_exact {m : Nat} (xs : Draws m) :
    je (returnLoop xs 0#32) = xs.any Option.isNone :=
  rng_test xs _ (returnLoop_refines xs false (zero m))

/-- The two unresolved observations agree when the fixed-width public
    sampling bound and provider failure predicate agree. Draw values and
    their eligibility bits are unconstrained across calls. -/
theorem slices_equal {m : Nat} (a b : Tapes (m+1)) (boundA boundB : Bytes (m+1))
    (B : Nat) (left : bigEndian boundA = B^2) (right : bigEndian boundB = B^2)
    (provider : (List.ofFn a).any Option.isNone = (List.ofFn b).any Option.isNone) :
    maskSlice (boundA 0) = maskSlice (boundB 0) ∧
    je (returnLoop (List.ofFn a) 0#32) = je (returnLoop (List.ofFn b) 0#32) := by
  exact ⟨mask_trace _ _ _ left right,
    (comparison_exact _).trans (provider.trans (comparison_exact _).symm)⟩

#print axioms counter_step
#print axioms returnLoop_refines
#print axioms comparison_exact
#print axioms slices_equal
#print axioms jb_iff
#print axioms mask_exact
#print axioms mask_trace
#print axioms je_exact
#print axioms rng_test
#print axioms rng_trace
end Chord.C90.Binary
