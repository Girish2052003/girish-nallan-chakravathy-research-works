import Chord
import Wire

/-! Concrete Chord packing. Salt and sender travel in the same integer
    as the body. Public validation is abstract and only assumed complete
    for honest folded senders. -/
namespace Chord.Concrete
open ChordWire

variable {h S w : Nat}

def join (q : Packet h S) : Nat :=
  (h+1) * ((h+1) * ((h+1) * q.1.val + q.2.1.val) + q.2.2.1.val) + q.2.2.2.val

def limit (h S : Nat) := (h+1) * ((h+1) * ((h+1)*S))

theorem join_bound (q : Packet h S) : join q < limit h S :=
  append_bound (append_bound (append_bound q.1.isLt q.2.1.isLt)
    q.2.2.1.isLt) q.2.2.2.isLt

theorem limit_formula (h S : Nat) : limit h S = S*(h+1)^3 := by
  simp only [limit,Nat.pow_succ,Nat.pow_zero,Nat.one_mul]
  ac_rfl

def lowDigit (h n : Nat) : Digit h := ⟨n % (h+1),Nat.mod_lt _ (Nat.succ_pos h)⟩

def split (h S : Nat) (n : Nat) : Option (Packet h S) :=
  let p := n / (h+1)
  let r := p / (h+1)
  let a := r / (h+1)
  if e : a < S then some (⟨a,e⟩, lowDigit h r, lowDigit h p, lowDigit h n) else none

private theorem high (n : Nat) (d : Digit h) :
    ((h+1)*n+d.val)/(h+1) = n := by
  rw [Nat.mul_add_div (Nat.succ_pos h),Nat.div_eq_of_lt d.isLt, Nat.add_zero]

private theorem low (n : Nat) (d : Digit h) :
    lowDigit h ((h+1)*n+d.val) = d := by
  apply Fin.ext
  change ((h+1)*n+d.val) % (h+1) = d.val
  rw [Nat.mul_add_mod,Nat.mod_eq_of_lt d.isLt]

theorem split_join (q : Packet h S) : split h S (join q) = some q := by
  simp only [split,join,high,low,dif_pos q.1.isLt]

theorem join_split (n : Nat) (q : Packet h S) (ok : split h S n = some q) :
    join q = n := by
  unfold split at ok
  dsimp only at ok
  split at ok
  · have eq := Option.some.inj ok
    rw [← eq]
    simp only [join,lowDigit,Nat.div_add_mod]
  · contradiction

def codec (h S w : Nat) (valid : Digit h → Bool) : Codec h S Bytes where
  pack := fun q => encode w (join q)
  parse := fun bs => do
    let n ← read w (limit h S) bs
    let p ← split h S n
    if valid p.2.1 then some p else none

theorem decoded (valid : Digit h → Bool) (q : Packet h S)
    (accepted : valid q.2.1 = true) (capacity : limit h S ≤ 256^w) :
    (codec h S w valid).parse ((codec h S w valid).pack q) = some q := by
  simp [codec,read_encode (join_bound q) capacity, split_join,accepted]

/-- Every successful parse returns a valid sender and round-trips exactly. -/
theorem original (valid : Digit h → Bool) (q : Packet h S) (bs : Bytes)
    (ok : (codec h S w valid).parse bs = some q) :
    valid q.2.1 = true ∧ (codec h S w valid).pack q = bs := by
  cases r : read w (limit h S) bs with
  | none => simp [codec,r] at ok
  | some n =>
    cases t : split h S n with
    | none => simp [codec,r,t] at ok
    | some p =>
      by_cases good : valid p.2.1 = true
      · have eq : p = q := by simpa [codec,r,t,good] using ok
        subst p
        refine ⟨good,?_⟩
        change encode w (join q) = bs
        rw [join_split n q t]
        exact (canonical r).2
      · simp [codec,r,t,good] at ok

variable {Γ K : Type} (X : Action h Γ) (valid : Digit h → Bool)
  (complete : ∀ b, valid (public X b) = true) (capacity : limit h S ≤ 256^w)
  (G : Msg h → Γ × Fin S) (H : Msg h → K) (a : Γ)

include complete capacity in
theorem honest_parser : honest X (codec h S w valid) G a := by
  intro m
  exact decoded valid _ (complete (G m).1) capacity

include complete capacity in
theorem honest_bytes (m : Msg h) :
    decaps X (codec h S w valid) G H a
      (encrypt X (codec h S w valid) G (public X a) m) = some (H m) :=
  T7 X _ G H a (honest_parser X valid complete capacity G a) m

include complete capacity in
theorem accepted_bytes (bs : Bytes) (k : K) :
    decaps X (codec h S w valid) G H a bs = some k ↔
      ∃ m, encrypt X (codec h S w valid) G (public X a) m = bs ∧ H m = k :=
  T8 X _ G H a (honest_parser X valid complete capacity G a) bs k

include complete capacity in
theorem image_injective :
    ∀ m n, encrypt X (codec h S w valid) G (public X a) m =
      encrypt X (codec h S w valid) G (public X a) n → m = n :=
  injection X _ G a (honest_parser X valid complete capacity G a)

#print axioms join_bound
#print axioms limit_formula
#print axioms split_join
#print axioms join_split
#print axioms decoded
#print axioms original
#print axioms honest_parser
#print axioms honest_bytes
#print axioms accepted_bytes
#print axioms image_injective
end Chord.Concrete
