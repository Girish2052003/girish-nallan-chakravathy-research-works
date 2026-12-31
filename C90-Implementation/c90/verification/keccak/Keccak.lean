import Lanes
import ShakeTables

/- The two concrete word layouts and the round equations, with no oracle
   assumption. Indices are in Z/5Z. A state is addressed by x then y. -/
namespace Chord.C90.Keccak
open Chord.C90.Lanes

abbrev I := Fin 5
abbrev Round := Fin 24
abbrev Wide := BitVec 64
abbrev Pair := Word × Word
abbrev State (α : Type) := I → I → α

def pi (x y : I) := (y, 2*x + 3*y)
def source (x y : I) := (x + 3*y, x)

theorem all_coordinates :
    ∀ x y, source (pi x y).1 (pi x y).2 = (x,y) ∧
      pi (source x y).1 (source x y).2 = (x,y) := by decide +kernel

/-- Starting at (1,0), visit each nonzero coordinate by pi. -/
def walk : Nat → I × I
  | 0 => (1,0)
  | t+1 => let u := walk t; pi u.1 u.2

def rho (x y : I) : Nat :=
  match (List.range 24).find? (fun t => walk t == (x,y)) with
  | none => 0
  | some t => ((t+1)*(t+2)/2)%64

def rotation (x y : I) := offsets[x.val+5*y.val]?.getD 0

set_option maxHeartbeats 6000000 in
theorem rotation_table :
    ∀ x y, rotation x y = rho x y ∧ rotation x y < 64 := by decide +kernel

/-- LFSR86540, low bit first. 0x71 gives the feedback taps. -/
def advance (s : Nat) :=
  ((s*2)%256) ^^^ (if s < 128 then 0 else 0x71)

def seven (s : Nat) : Nat × Nat :=
  (List.range 7).foldl (fun (v : Nat × Nat) j =>
    (advance v.1, v.2 + v.1%2 * 2^(2^j-1))) (s,0)

def generator : Nat → Nat
  | 0 => 1
  | r+1 => (seven (generator r)).1

def rc (r : Round) : Wide := BitVec.ofNat 64 (seven (generator r.val)).2
def cConstant (r : Round) : Pair :=
  let v := constants[r.val]?.getD (0,0)
  (BitVec.ofNat 32 v.1, BitVec.ofNat 32 v.2)

def pack (p : Pair) : Wide := join p.1 p.2
def liftState (a : State Pair) : State Wide := fun x y => pack (a x y)

set_option maxHeartbeats 6000000 in
set_option maxRecDepth 8000 in
theorem all_constants : ∀ r, pack (cConstant r) = rc r := by decide +kernel

theorem table_sizes : constants.length = 24 ∧ offsets.length = 25 ∧
    (constants.all (fun v => v.1 < 2^32 && v.2 < 2^32)) = true := by decide +kernel

def sx (a b : Pair) : Pair := (a.1 ^^^ b.1, a.2 ^^^ b.2)
def sc (a b c : Pair) : Pair :=
  (a.1 ^^^ (~~~b.1 &&& c.1), a.2 ^^^ (~~~b.2 &&& c.2))
def sr (a : Pair) (r : Nat) : Pair :=
  let p := if r ≥ 32 then (a.2,a.1) else a
  let k := if r ≥ 32 then r-32 else r
  (half p.1 p.2 k, half p.2 p.1 k)

theorem pack_xor (a b : Pair) : pack (sx a b) = pack a ^^^ pack b :=
  xor_exact a.1 a.2 b.1 b.2

theorem pack_chi (a b c : Pair) : pack (sc a b c) =
    pack a ^^^ (~~~(pack b) &&& pack c) :=
  chi_exact a.1 a.2 b.1 b.2 c.1 c.2

theorem pack_rot (a : Pair) (r : Nat) (hr : r < 64) :
    pack (sr a r) = (pack a).rotateLeft r := by
  rw [show pack (sr a r) = rotate a.1 a.2 r by
        by_cases h : 32 ≤ r <;> simp [pack,sr,rotate,turn,h,ge_iff_le]]
  exact rotate_exact a.1 a.2 r hr

def col {α : Type} (op : α → α → α) (a : State α) (x : I) :=
  op (op (op (op (a x 0) (a x 1)) (a x 2)) (a x 3)) (a x 4)

def cTheta (a : State Pair) (x y : I) :=
  sx (a x y) (sx (col sx a (x+4)) (sr (col sx a (x+1)) 1))

def theta (a : State Wide) (x y : I) :=
  a x y ^^^ (col (· ^^^ ·) a (x+4) ^^^ (col (· ^^^ ·) a (x+1)).rotateLeft 1)

theorem theta_matches (a : State Pair) (x y : I) :
    pack (cTheta a x y) = theta (liftState a) x y := by
  simp only [cTheta,theta,col,pack_xor,pack_rot _ 1 (by decide),liftState]

def cMix (a : State Pair) (x y : I) :=
  let u := source x y
  sr (cTheta a u.1 u.2) (rotation u.1 u.2)
def mix (a : State Wide) (x y : I) :=
  let u := source x y
  (theta a u.1 u.2).rotateLeft (rho u.1 u.2)

theorem mix_matches (a : State Pair) (x y : I) :
    pack (cMix a x y) = mix (liftState a) x y := by
  let u := source x y
  have h := rotation_table u.1 u.2
  exact (pack_rot (cTheta a u.1 u.2) _ h.2).trans
    (by rw [theta_matches, h.1]; rfl)

def cRound (r : Round) (a : State Pair) (x y : I) :=
  let b := cMix a
  let v := sc (b x y) (b (x+1) y) (b (x+2) y)
  if x = 0 ∧ y = 0 then sx v (cConstant r) else v

def round (r : Round) (a : State Wide) (x y : I) :=
  let b := mix a
  let v := b x y ^^^ (~~~(b (x+1) y) &&& b (x+2) y)
  if x = 0 ∧ y = 0 then v ^^^ rc r else v

theorem one_round (r : Round) (a : State Pair) :
    liftState (cRound r a) = round r (liftState a) := by
  funext x y
  simp only [liftState,cRound,round]
  split <;> simp only [pack_xor,pack_chi,mix_matches,all_constants,liftState]

theorem rounds (rs : List Round) (a : State Pair) :
    liftState (rs.foldl (fun s r => cRound r s) a) =
      rs.foldl (fun s r => round r s) (liftState a) := by
  induction rs generalizing a with
  | nil => rfl
  | cons r rs ih => simp only [List.foldl_cons,ih,one_round]

def permuteC (a : State Pair) := (List.finRange 24).foldl (fun s r => cRound r s) a
def permute64 (a : State Wide) := (List.finRange 24).foldl (fun s r => round r s) a

theorem keccak_f (a : State Pair) :
    liftState (permuteC a) = permute64 (liftState a) := rounds _ _

#print axioms all_coordinates
#print axioms rotation_table
#print axioms all_constants
#print axioms table_sizes
#print axioms pack_xor
#print axioms pack_chi
#print axioms pack_rot
#print axioms theta_matches
#print axioms mix_matches
#print axioms one_round
#print axioms rounds
#print axioms keccak_f
end Chord.C90.Keccak
