import Finalize

/-! Read-through arguments and the in-place descending division loop. -/
namespace Chord.C90.Trace.Reads

theorem little_congr {s t : Store} {n start : Nat}
    (agree : ∀ i, start ≤ i → i < start+n → s i = t i) :
    little s start n = little t start n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih =>
    rw [little,little,agree _ (by omega) (by omega)]
    rw [ih (fun _ _ _ => agree _ (by omega) (by omega))]

def typed (bytes w : Nat) (rows : List Fetch) (d : Selection) :=
  match rows[d.index]? with
  | none => false
  | some r =>
    decide (r.pc = d.pc ∧ r.width = w ∧ r.part.lo = 0 ∧ r.part.hi = bytes ∧
            r.last + r.width ≤ bytes ∧ 0 < w)

def ScalarReads (bytes w : Nat) (rows : List Fetch) (dir : List Selection) :=
  ∀ d ∈ dir, ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
    ∀ off, r.first ≤ off → off ≤ r.last →
    ∀ s : Store, ∀ base, little s (base+off) r.width =
      extract (little s base bytes) off w

theorem scalar_reads {bytes w : Nat} {rows : List Fetch} {dir : List Selection}
    (pass : dir.all (typed bytes w rows) = true) :
    ScalarReads bytes w rows dir := by
  intro d mem
  have ref := List.all_eq_true.mp pass d mem
  unfold typed at ref
  cases h : rows[d.index]? with
  | none => simp [h] at ref
  | some r =>
    simp only [h,decide_eq_true_eq] at ref
    refine ⟨r,rfl,ref.1,?_⟩
    intro off lo hi s base
    rw [ref.2.1,read_part (by omega)]

def decPointer (w cur : Nat) := (cur+2^64-w)%2^64
def savedAddress (w cur : Nat) := (decPointer w cur+w)%2^64

/-- At the final store the pre-decrement can wrap. The memory
operand adds the width back to the decremented pointer. -/
theorem restored {cur w : Nat} (fits : cur < 2^64) (size : w = 2 ∨ w = 4) :
    savedAddress w cur = cur := by
  unfold savedAddress decPointer
  rcases size with rfl|rfl <;> omega

inductive AtWord (w base : Nat) (old : Store) : Nat → Store → Prop where
  | top : AtWord w base old ((base+128)%2^64) old
  | next {cur : Nat} {s : Store} (pre : AtWord w base old cur s)
      (jne : base ≠ cur) (written : Store) :
      AtWord w base old (decPointer w cur)
        (putRange ⟨savedAddress w cur,savedAddress w cur+w⟩ written s)

theorem low_prefix {w base cur : Nat} {old s : Store}
    (size : w = 2 ∨ w = 4) (fits : base+128+w ≤ 2^64)
    (step : AtWord w base old cur s) :
    base ≤ cur ∧ cur ≤ base+128 ∧ (cur-base)%w = 0 ∧
      ∀ i, i < cur+w → s i = old i := by
  induction step with
  | top =>
    have good : base+128 < 2^64 := by omega
    rw [Nat.mod_eq_of_lt good]
    rcases size with rfl|rfl <;> exact ⟨by omega,by omega,by omega,fun _ _ => rfl⟩
  | @next cur s pre jne written ih =>
    obtain ⟨low,hi,divides,same⟩ := ih
    rw [restored (by omega) size]
    have eq : decPointer w cur = cur-w := by
      unfold decPointer
      rcases size with rfl|rfl <;> omega
    rw [eq]
    have range : base+w ≤ cur := by rcases size with rfl|rfl <;> omega
    refine ⟨by omega,by omega,?_,?_⟩
    · rcases size with rfl|rfl <;> omega
    · intro i less
      simp only [putRange,if_neg (show ¬(cur ≤ i ∧ i < cur+w) by omega)]
      exact same i (by omega)

def InPlace (rows : List Fetch) (d : Selection) (w : Nat) :=
  ∃ r, rows[d.index]? = some r ∧ r.pc = d.pc ∧
    ∀ base, base+128+w ≤ 2^64 →
    ∀ old cur s, AtWord w base old cur s →
      r.first ≤ cur-base ∧ cur-base ≤ r.last ∧
      savedAddress w cur = cur ∧
      little s cur r.width = extract (little old base (128+w)) (cur-base) w

theorem in_place {rows : List Fetch} {d : Selection} {w : Nat}
    (size : w = 2 ∨ w = 4)
    (pass : (match rows[d.index]? with
        | some r => decide (r.pc = d.pc ∧ r.width = w ∧ r.first = 0 ∧ r.last = 128)
        | none => false) = true) : InPlace rows d w := by
  unfold InPlace
  cases h : rows[d.index]? with
  | none => simp [h] at pass
  | some r =>
    simp only [h,decide_eq_true_eq] at pass
    refine ⟨r,rfl,pass.1,?_⟩
    intro base fits old cur s step
    obtain ⟨lo,hi,_,agree⟩ := low_prefix size fits step
    refine ⟨by omega,by omega,restored (by omega) size,?_⟩
    rw [pass.2.1,read_part (by omega),show base+(cur-base)=cur by omega]
    exact little_congr (fun i _ h => agree i h)

#print axioms little_congr
#print axioms scalar_reads
#print axioms restored
#print axioms low_prefix
#print axioms in_place
end Chord.C90.Trace.Reads
