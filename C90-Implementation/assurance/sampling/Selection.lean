import Std

/-! Exact preimage statements for the ideal finite-tape sampler.
The raw inputs here are uniformly counted and independent. This file
does not assign a distribution to a real entropy provider. -/
namespace Chord.Selection

structure Match (α β : Type) where
  forward : α → β
  backward : β → α
  left : ∀ a, backward (forward a) = a
  right : ∀ b, forward (backward b) = b

variable {α : Type} [DecidableEq α]

def first (good : α → Bool) : List α → Option α
  | [] => none
  | i::xs => if good i then some i else first good xs

def swap (x y i : α) := if i = x then y else if i = y then x else i

theorem swap_twice (x y i : α) : swap x y (swap x y i) = i := by
  by_cases a : i = x
  · subst i; by_cases b : y = x <;> simp [swap,b]
  by_cases b : i = y
  · subst i; simp [swap,a]
  simp [swap,a,b]

theorem swap_back (x y : α) (xs : List α) :
    (xs.map (swap x y)).map (swap x y) = xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih => simp only [List.map_cons, swap_twice, ih]

variable {good : α → Bool} {x y : α}

/-- Swapping two eligible values preserves the position of the first hit. -/
theorem first_swap (gx : good x = true) (gy : good y = true) (xs : List α) :
    first good (xs.map (swap x y)) = (first good xs).map (swap x y) := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have h : good (swap x y a) = good a := by
      by_cases ax : a = x
      · subst a; simp [swap,gx,gy]
      by_cases ay : a = y
      · subst a; simp [swap,ax,gx,gy]
      simp [swap,ax,ay]
    cases ha : good a <;> simp [first,h,ha,ih]

def Fiber (n : Nat) (good : α → Bool) (x : α) :=
  {xs : List α // xs.length = n ∧ first good xs = some x}

def exchange (n : Nat) (gx : good x = true) (gy : good y = true) :
    Match (Fiber n good x) (Fiber n good y) where
  forward := fun xs => ⟨xs.val.map (swap x y),
    by simp only [List.length_map,xs.property.1],
    by rw [first_swap gx gy, xs.property.2]; simp [swap]⟩
  backward := fun xs => ⟨xs.val.map (swap x y),
    by simp only [List.length_map,xs.property.1],
    by
      rw [first_swap gx gy,xs.property.2]
      by_cases b : y = x <;> simp [swap,b]⟩
  left := fun xs => Subtype.ext (swap_back x y xs.val)
  right := fun xs => Subtype.ext (swap_back x y xs.val)

omit [DecidableEq α] in
theorem no_hit (good : α → Bool) (xs : List α) :
    first good xs = none ↔ ∀ i ∈ xs, good i = false := by
  induction xs with
  | nil => simp [first]
  | cons a xs ih => cases ha : good a <;> simp [first,ha,ih]

omit [DecidableEq α] in
theorem recover (xs ys : List {i : α // good i = false})
    (eq : xs.map Subtype.val = ys.map Subtype.val) : xs = ys := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all
  | cons x xs ih =>
    cases ys with
    | nil => simp at eq
    | cons y ys =>
      obtain ⟨a,b⟩ := List.cons.inj eq
      rw [show x = y from Subtype.ext a, ih ys b]

/-- At fixed n the failed tapes are precisely lists of n failed single draws. -/
def failures (n : Nat) (good : α → Bool) :
    Match {xs : List α // xs.length = n ∧ first good xs = none}
          {xs : List {i : α // good i = false} // xs.length = n} where
  forward := fun xs => ⟨xs.val.attach.map (fun v =>
      ⟨v.val,(no_hit good xs.val).mp xs.property.2 v.val v.property⟩),
      by simp [xs.property.1]⟩
  backward := fun xs => ⟨xs.val.map Subtype.val, by simp [xs.property],
      by
        apply (no_hit good _).mpr
        intro i hi
        obtain ⟨v,_,rfl⟩ := List.mem_map.mp hi
        exact v.property⟩
  left := by
    intro xs
    apply Subtype.ext
    simp [List.map_map,Function.comp_def]
  right := by
    intro xs
    apply Subtype.ext
    apply recover
    simp [List.map_map,Function.comp_def]

/-- Discarding high bits. A given low symbol has exactly k preimages. -/
def lowFiber (k m : Nat) (a : Fin m) :=
  {u : Fin (k*m) // u.val % m = a.val}

def lowSymbols (k m : Nat) (a : Fin m) : Match (lowFiber k m a) (Fin k) where
  forward := fun u => ⟨u.val.val / m, (Nat.div_lt_iff_lt_mul (by have := a.isLt; omega)).mpr u.val.isLt⟩
  backward := fun h =>
    ⟨⟨a.val + h.val*m, by
      have := Nat.mul_le_mul_right m h.isLt
      rw [Nat.succ_mul] at this
      have := a.isLt
      omega⟩, by simp [Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt a.isLt]⟩
  left := by
    intro u
    apply Subtype.ext
    apply Fin.ext
    change a.val + (u.val.val/m)*m = u.val.val
    have e := Nat.mod_add_div u.val.val m
    rw [u.property, Nat.mul_comm] at e
    exact e
  right := by
    intro h
    apply Fin.ext
    change (a.val+h.val*m)/m = h.val
    rw [Nat.add_mul_div_right _ _ (by have := a.isLt; omega),Nat.div_eq_of_lt a.isLt,Nat.zero_add]

#print axioms first_swap
#print axioms exchange
#print axioms no_hit
#print axioms failures
#print axioms lowSymbols
end Chord.Selection
