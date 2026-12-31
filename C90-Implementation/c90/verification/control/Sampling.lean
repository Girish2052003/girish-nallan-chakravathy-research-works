import Control

/-! draw_message, from the top-byte mask to first eligible selection. -/
namespace Chord.C90.Control.Sampling

variable {n c : Nat}

/-- Natural number model of the unsigned subtraction, right shift, and
    low bit extraction. The subtrahend never exceeds 256. -/
def borrow (width : Nat) (x y : Octet) (v : Bool) : Bool :=
  let difference := (x.toNat + 2^width - (y.toNat + v.toNat)) % 2^width
  decide ((difference / 256) % 2 = 1)

theorem borrow_exact (w : Nat) (width : w = 16 ∨ w = 32 ∨ w = 64)
    (x y : Octet) (v : Bool) :
    borrow w x y v = decide (x.toNat < y.toNat + v.toNat) := by
  have hx : x.toNat < 256 := x.isLt
  have hy : y.toNat < 256 := y.isLt
  rcases width with rfl|rfl|rfl <;> cases v <;>
    simp only [borrow,Bool.toNat_false,Bool.toNat_true,decide_eq_decide] <;> omega

/-- The order of visitation in below is least significant byte first. -/
def compareLoop (w : Nat) : List (Octet × Octet) → Bool → Bool
  | [], v => v
  | (x,y) :: tail, v => compareLoop w tail (borrow w x y v)

def value : List Octet → Nat
  | [] => 0
  | b :: tail => b.toNat + 256 * value tail

theorem compare_exact (w : Nat) (width : w = 16 ∨ w = 32 ∨ w = 64)
    (xs : List (Octet × Octet)) (v : Bool) :
    compareLoop w xs v = true ↔ value (xs.map Prod.fst) < value (xs.map Prod.snd) + v.toNat := by
  induction xs generalizing v with
  | nil => cases v <;> simp [compareLoop,value]
  | cons p tail ih =>
    obtain ⟨x,y⟩ := p
    have hx : x.toNat < 256 := x.isLt
    have hy : y.toNat < 256 := y.isLt
    have hv : v.toNat ≤ 1 := by cases v <;> decide
    rw [compareLoop,ih,borrow_exact w width]
    simp only [List.map_cons,value]
    by_cases h : x.toNat < y.toNat + v.toNat <;> simp [h] <;> omega

def below (w : Nat) (a b : Bytes n) :=
  compareLoop w (List.ofFn (fun i => (a i,b i))).reverse false

def bigEndian (a : Bytes n) := value (List.ofFn a).reverse

theorem mapOf {α β : Type} (f : Fin n → α) (g : α → β) :
    (List.ofFn f).map g = List.ofFn (fun i => g (f i)) := by
  apply List.ext_getElem
  · simp
  · intro i hi hj
    simp

theorem below_exact (w : Nat) (width : w = 16 ∨ w = 32 ∨ w = 64)
    (a b : Bytes n) : below w a b = decide (bigEndian a < bigEndian b) := by
  apply Bool.eq_iff_iff.mpr
  rw [below,compare_exact w width]
  simp [List.map_reverse,mapOf,bigEndian,Function.comp_def]

/-- Mask decreases on each iteration, stopping once the next shift would
    be too small to cover the top byte of the encoded bound. -/
def topMask (h m : Nat) : Nat :=
  if m/2 ≥ h ∧ m ≠ 0 then topMask h (m/2) else m
termination_by m
decreasing_by omega

theorem mask_bounds (h m : Nat) (le : h ≤ m) :
    h ≤ topMask h m ∧ topMask h m ≤ m ∧
      (topMask h m / 2 < h ∨ topMask h m = 0) := by
  induction m using Nat.strongRecOn with
  | ind m ih =>
    rw [topMask]
    split
    · rename_i test
      have rec := ih (m/2) (by omega) test.1
      omega
    · omega

def masked (raw bound : Bytes (n+1)) : Bytes (n+1) :=
  fun i => if i.val = 0 then raw i &&& BitVec.ofNat 8 (topMask (bound 0).toNat 255)
    else raw i

def candidate (w : Nat) (bound raw : Bytes (n+1)) : Draw (n+1) :=
  let bytes := masked raw bound
  ⟨bytes, below w bytes bound⟩

def eligible (bound raw : Bytes (n+1)) : Draw (n+1) :=
  let bytes := masked raw bound
  ⟨bytes, decide (bigEndian bytes < bigEndian bound)⟩

theorem candidate_exact (w : Nat) (width : w = 16 ∨ w = 32 ∨ w = 64)
    (bound raw : Bytes (n+1)) : candidate w bound raw = eligible bound raw := by
  simp [candidate,eligible,below_exact w width]

/-- m is positive. bound is the supplied big-endian bound buffer, intended
    to contain B². The callback absorbs digit decoding and encryption. -/
theorem encaps_from_raw (w : Nat) (width : w = 16 ∨ w = 32 ∨ w = 64)
    (publicValid : Bool) (bound : Bytes (n+1))
    (raw : Fin 256 → Option (Bytes (n+1))) (enc : Bytes (n+1) → Encryption c) :
    encBody publicValid (fun i => (raw i).map (candidate w bound)) enc =
    encSpec publicValid (fun i => (raw i).map (eligible bound)) enc := by
  have equal : candidate w bound = eligible bound := funext (candidate_exact w width bound)
  rw [equal,enc_exact]

#print axioms borrow_exact
#print axioms compare_exact
#print axioms below_exact
#print axioms mask_bounds
#print axioms candidate_exact
#print axioms encaps_from_raw
end Chord.C90.Control.Sampling
