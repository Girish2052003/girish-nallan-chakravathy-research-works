import Uniformity

/-! Masked rejection sampling of two base-B digits. Candidate tapes are
    drawn independently and uniformly. No failure of a callback or of
    the arithmetic is modeled in this sampling law. -/
namespace Chord.MessageDraw
open Fintype Chord.Counting Chord.Tapes Chord.Randomized
open scoped Classical
noncomputable section

variable {h L k n : ℕ}

def size (h : ℕ) := (h+1)*(h+1)

theorem size_card (h : ℕ) : size h = card (Msg h) := by
  rw [message_card,Nat.pow_two,size]

theorem size_pos (h : ℕ) : 0 < size h := Nat.mul_pos (Nat.succ_pos _) (Nat.succ_pos _)

def number (m : Msg h) := (h+1)*m.1.val + m.2.val

def split (h x : ℕ) : Msg h := ((x / (h+1) : ℕ), (x : ℕ))

theorem number_bound (m : Msg h) : number m < size h :=
  ChordWire.append_bound (ZMod.val_lt m.1) (ZMod.val_lt m.2)

theorem split_number (m : Msg h) : split h (number m) = m := by
  apply Prod.ext
  · simp only [split,number,Nat.mul_add_div (Nat.succ_pos _),Nat.div_eq_of_lt (ZMod.val_lt m.2),
      Nat.add_zero,ZMod.natCast_zmod_val]
  · apply ZMod.val_injective (h+1)
    simp only [split,number,ZMod.val_natCast,Nat.mul_add_mod,Nat.mod_eq_of_lt (ZMod.val_lt m.2)]

theorem number_split (x : ℕ) (bound : x < size h) : number (split h x) = x := by
  have sm : x / (h+1) < h+1 := (Nat.div_lt_iff_lt_mul (Nat.succ_pos _)).mpr bound
  simp only [number,split,ZMod.val_natCast,Nat.mod_eq_of_lt sm,Nat.div_add_mod]

theorem number_injective : Function.Injective (number (h := h)) := by
  intro m m' eq
  have z := congrArg (split h) eq
  rwa [split_number,split_number] at z

def good (h : ℕ) (x : Fin L) := decide (x.val < size h)
def decodeDraw (h : ℕ) (xs : List.Vector (Fin L) n) :=
  (Rejection.pick (good h) n xs).map (fun i => split h i.val)

variable (room : size h ≤ L)

def code (room : size h ≤ L) (m : Msg h) : Fin L :=
  ⟨number m,Nat.lt_of_lt_of_le (number_bound m) room⟩

theorem code_ok (m : Msg h) : good h (code room m) = true :=
  decide_eq_true (number_bound m)

def eligible (room : size h ≤ L) : Rejection.Yes (good (L := L) h) ≃ Msg h where
  toFun := fun x => split h x.val.val
  invFun := fun m => ⟨code room m,code_ok room m⟩
  left_inv := fun x => Subtype.ext (Fin.ext (number_split _ (of_decide_eq_true x.2)))
  right_inv := split_number

include room in
theorem good_count : card (Rejection.Yes (good (L := L) h)) = size h :=
  (card_congr (eligible room)).trans (size_card h).symm

include room in
theorem bad_count : card (Rejection.No (good (L := L) h)) = L - size h := by
  rw [Rejection.partition,card_fin,good_count room]

theorem choose_iff (xs : List.Vector (Fin L) n) (m : Msg h) :
    decodeDraw h xs = some m ↔ Rejection.pick (good h) n xs = some (code room m) := by
  unfold decodeDraw
  cases t : Rejection.pick (good h) n xs with
  | none => simp
  | some x =>
    have ok : good h x = true := Rejection.first_eligible (good h) _ t
    have eq := number_split x.val (of_decide_eq_true ok : x.val < size h)
    change some (split h x.val) = some m ↔ some x = some (code room m)
    rw [Option.some.injEq,Option.some.injEq]
    constructor
    · intro e
      exact Fin.ext (eq.symm.trans (congrArg number e))
    · intro e
      rw [e]
      exact split_number m

theorem choice_mass (m : Msg h) (n : ℕ) :
    mass (decodeDraw h : List.Vector (Fin L) n → _) (some m) =
      mass (Rejection.pick (good h) n) (some (code room m)) := by
  have eq := points_transport (decodeDraw h : List.Vector (Fin L) n → _) (some m)
    (Rejection.pick (good h) n) (some (code room m))
    (Equiv.subtypeEquivRight (fun xs => choose_iff room xs m))
  rw [mass,eq,mass]

theorem miss_mass (h L n : ℕ) :
    mass (decodeDraw h : List.Vector (Fin L) n → _) none =
      mass (Rejection.pick (good (L := L) h) n) none := by
  have eq := points_transport (decodeDraw h : List.Vector (Fin L) n → _) none
    (Rejection.pick (good h) n) none
    (Equiv.subtypeEquivRight (fun xs => by simp [decodeDraw]))
  rw [mass,eq,mass]

include room in
theorem retry (n : ℕ) : mass (decodeDraw h : List.Vector (Fin L) n → _) none =
    (((L - size h : ℕ) : ℚ) / L)^n := by
  rw [miss_mass,Rejection.failure,bad_count room,card_fin]

include room in
theorem retry_at_most_half_power (upper : L ≤ 2*size h) (n : ℕ) :
    mass (decodeDraw h : List.Vector (Fin L) n → _) none ≤ (1/2 : ℚ)^n := by
  rw [retry room]
  apply pow_le_pow_left₀ (div_nonneg (Nat.cast_nonneg _) (Nat.cast_nonneg _))
  have p := Nat.lt_of_lt_of_le (size_pos h) room
  have c := (div_le_div_iff₀ (Nat.cast_pos.mpr p)
    (Nat.cast_pos.mpr (by decide : 0 < (2:ℕ)) : (0:ℚ) < ↑(2:ℕ))).mpr
      (show ((↑(L-size h : ℕ) : ℚ)*↑(2:ℕ)) ≤ ↑(1:ℕ)*↑L by
        rw [← Nat.cast_mul,← Nat.cast_mul,Nat.cast_le]; omega)
  simpa only [Nat.cast_one,Nat.cast_ofNat] using c

include room in
theorem live (budget : 0 < n) :
    mass (decodeDraw h : List.Vector (Fin L) n → _) none < 1 := by
  rw [miss_mass]
  exact Rejection.failure_strict _ _ (code_ok room 0) budget

include room in
theorem exact (m : Msg h) (n : ℕ) :
    mass (decodeDraw h : List.Vector (Fin L) n → _) (some m) =
      (1 - (((L - size h : ℕ) : ℚ) / L)^n) / (size h : ℚ) := by
  rw [choice_mass room,Rejection.hit _ _ (code_ok room m),Rejection.failure,
    bad_count room,good_count room,card_fin]

include room in
theorem conditional (m : Msg h) (budget : 0 < n) :
    let draw := (decodeDraw h : List.Vector (Fin L) n → _)
    mass draw (some m) / (1 - mass draw none) = 1 / (card (Msg h) : ℚ) := by
  dsimp only
  rw [choice_mass room,miss_mass,Rejection.conditioned _ _ (code_ok room m) budget,
    good_count room,size_card]

def bytesDraw (h k : ℕ) (pos : 0 < L) (xs : List.Vector (Fin (k*L)) n) :=
  decodeDraw h (xs.map (fun x => (trim (Equiv.refl _) k pos x).1))

theorem bytes_law (h : ℕ) (unused : 0 < k) (pos : 0 < L) (result : Option (Msg h)) :
    mass (bytesDraw h k pos : List.Vector (Fin (k*L)) n → _) result =
    mass (decodeDraw h : List.Vector (Fin L) n → _) result := by
  letI : NeZero k := ⟨Nat.ne_of_gt unused⟩
  exact trim_batch (trim (Equiv.refl _) k pos) n _ _

#print axioms size_card
#print axioms size_pos
#print axioms number_bound
#print axioms split_number
#print axioms number_split
#print axioms number_injective
#print axioms code_ok
#print axioms good_count
#print axioms bad_count
#print axioms choose_iff
#print axioms choice_mass
#print axioms miss_mass
#print axioms retry
#print axioms retry_at_most_half_power
#print axioms live
#print axioms exact
#print axioms conditional
#print axioms bytes_law
end
end Chord.MessageDraw
