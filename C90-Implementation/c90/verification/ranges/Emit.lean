import Widths
import Wire

/-! Value and layout refinement for the reverse byte loop. A word load
reads the indicated limb of a stable little-endian integer. The output
buffer can initially contain arbitrary bytes. -/
namespace Chord.C90.Trace.Ranges
open ChordWire

def limb (w x i : Nat) : Nat := x / 256^(w*(i/w)) % 256^w

def count (w i : Nat) : Nat := (((i % 2^32) &&& (w-1)) <<< 3) % 32

/-- MOVZX then SAR in the two-byte build. MOV then SHR in the other. -/
def emit (w x i : Nat) : Byte :=
  let v := BitVec.ofNat 32 (limb w x i)
  let r := if w = 2 then v.sshiftRight (count w i) else v >>> count w i
  ⟨r.toNat % 256, Nat.mod_lt _ (by decide)⟩

def lowByte (x i : Nat) : Byte :=
  ⟨x / 256^i % 256, Nat.mod_lt _ (by decide)⟩

theorem count_exact {w i : Nat} (mode : w = 2 ∨ w = 4) (small : i < 2^32) :
    count w i = 8*(i%w) := by
  unfold count
  rw [Nat.mod_eq_of_lt small,Nat.shiftLeft_eq]
  rcases mode with rfl | rfl
  · rw [Nat.and_two_pow_sub_one_eq_mod i 1]
    omega
  · rw [Nat.and_two_pow_sub_one_eq_mod i 2]
    omega

theorem limb_byte {w : Nat} (pos : 0 < w) (x i : Nat) :
    (limb w x i >>> (8*(i%w))) % 256 = (lowByte x i).val := by
  have dvd : 256^(i%w)*256 ∣ 256^w := by
    rw [← Nat.pow_succ]
    exact Nat.pow_dvd_pow _ (Nat.mod_lt _ pos)
  rw [Nat.shiftRight_eq_div_pow,Nat.pow_mul]
  change ((x / 256^(w*(i/w)) % 256^w) / 256^(i%w)) % 256 = x / 256^i % 256
  rw [← Nat.mod_mul_right_div_self, Nat.mod_mod_of_dvd _ dvd,
      Nat.mod_mul_right_div_self,Nat.div_div_eq_div_mul,
      ← Nat.pow_add,Nat.div_add_mod]

theorem emit_exact {w i : Nat} (mode : w = 2 ∨ w = 4) (small : i < 2^32) (x : Nat) :
    emit w x i = lowByte x i := by
  have bound : limb w x i < 256^w :=
    Nat.mod_lt _ (Nat.pow_pos (by decide))
  apply Fin.ext
  unfold emit
  dsimp only
  rw [count_exact mode small,← limb_byte (w:=w) (by omega)]
  rcases mode with rfl | rfl
  · have sign : (BitVec.ofNat 32 (limb 2 x i)).msb = false := by
      rw [BitVec.msb_eq_false_iff_two_mul_lt,BitVec.toNat_ofNat]
      omega
    rw [if_pos rfl,BitVec.toNat_sshiftRight_of_msb_false sign,BitVec.toNat_ofNat,
        Nat.mod_eq_of_lt (by omega : limb 2 x i < 2^32)]
  · rw [if_neg (by decide : (4:Nat) ≠ 2), BitVec.toNat_ushiftRight,BitVec.toNat_ofNat,
        Nat.mod_eq_of_lt (by omega : limb 4 x i < 2^32)]

theorem output_order (n x : Nat) :
    (List.range n).reverse.map (lowByte x) = encode n x := by
  induction n generalizing x with
  | zero => rfl
  | succ n ih =>
    rw [List.range_succ_eq_map,List.reverse_cons,← List.map_reverse,List.map_append,
        List.map_map]
    have h : lowByte x ∘ Nat.succ = lowByte (x/256) := by
      funext i
      apply Fin.ext
      simp only [Function.comp_apply,lowByte,Nat.div_div_eq_div_mul,Nat.pow_succ,
                 Nat.mul_comm 256]
    rw [h,ih]
    simp [encode,lowByte]

abbrev ByteStore := Nat → Byte

/-- Ordered stores to the proven sequence of addresses. -/
def deposit (base len w x : Nat) (old : ByteStore) (i : Nat) : ByteStore :=
  fun p => if p = base+(len-1-i) then emit w x i else old p

def prefixStore (base len w x k : Nat) (old : ByteStore) :=
  (List.range k).foldl (deposit base len w x) old

theorem deposits {base len w x k : Nat} (limit : k ≤ len) (old : ByteStore) (j : Nat)
    (inside : j < k) :
    prefixStore base len w x k old (base+(len-1-j)) = emit w x j := by
  induction k with
  | zero => omega
  | succ k ih =>
    rw [prefixStore,List.range_succ,List.foldl_append,List.foldl_cons,List.foldl_nil,deposit]
    by_cases h : j = k
    · simp [h]
    · rw [if_neg (by omega)]
      exact ih (by omega) (by omega)

theorem write_frame {base len w x k p : Nat} (limit : k ≤ len)
    (outside : p < base ∨ base+len ≤ p) (old : ByteStore) :
    prefixStore base len w x k old p = old p := by
  induction k with
  | zero => rfl
  | succ k ih =>
    rw [prefixStore,List.range_succ,List.foldl_append,List.foldl_cons,List.foldl_nil,
        deposit,if_neg (by omega)]
    exact ih (by omega)

def windowBytes (base len : Nat) (m : ByteStore) : Bytes :=
  (List.range len).map (fun i => m (base+i))

/-- The stores have the canonical wire order even if x is too large
    for this buffer. In that case the high bytes are discarded. -/
theorem write_wire {base len w capacity : Nat}
    (mode : (w = 2 ∧ capacity = 130) ∨ (w = 4 ∧ capacity = 132))
    (fits : len ≤ capacity) (x : Nat) (old : ByteStore) :
    windowBytes base len (prefixStore base len w x len old) = encode len x := by
  rw [windowBytes,← output_order]
  apply List.ext_getElem (by simp)
  intro j hj _
  simp only [List.length_map,List.length_range] at hj
  have h := deposits (base:=base) (w:=w) (x:=x) (Nat.le_refl len)
             old (len-1-j) (by omega)
  rw [show len-1-(len-1-j)=j by omega,emit_exact (by omega) (by omega)] at h
  simp only [List.getElem_map,List.getElem_reverse,List.length_range,List.getElem_range]
  exact h

theorem write_read {base len w capacity x : Nat}
    (mode : (w = 2 ∧ capacity = 130) ∨ (w = 4 ∧ capacity = 132))
    (fits : len ≤ capacity) (size : x < 256^len) (old : ByteStore) :
    decode (windowBytes base len (prefixStore base len w x len old)) = x := by
  rw [write_wire mode fits,decode_encode _ _ size]

/-- A store using the decrement first and then an address displacement
of one, with both operations wrapping as on the target machine. -/
def commitByte (w x i cursor : Nat) (m : ByteStore) : ByteStore :=
  fun p => if p = (retreat cursor + 1) % 2^64 then emit w x i else m p

theorem commit_next {base len capacity i cursor : Nat}
    (span : base+len < 2^64) (event : WriteVisit base len capacity i cursor)
    (w x : Nat) (old : ByteStore) :
    commitByte w x i cursor (prefixStore base len w x i old) =
      prefixStore base len w x ((i+1)%2^64) old := by
  have inv := write_invariant span event
  funext p
  rw [Nat.mod_eq_of_lt (show i+1 < 2^64 by omega),prefixStore,prefixStore,List.range_succ,
      List.foldl_append,List.foldl_cons,List.foldl_nil,commitByte,deposit,
      retreat_back (show cursor < 2^64 by omega),inv.2]

inductive AtStore (base len capacity w x : Nat) (old : ByteStore) :
    Nat → Nat → ByteStore → Prop where
  | start (nz : len ≠ 0) : AtStore base len capacity w x old 0
      ((base+(len-1)) % 2^64) old
  | again {i cursor m} (prev : AtStore base len capacity w x old i cursor m)
      (jae : (i+1)%2^64 ≤ min (len-1) (capacity-1)) :
      AtStore base len capacity w x old ((i+1)%2^64) (retreat cursor)
        (commitByte w x i cursor m)

theorem cursor_prefix {base len capacity w x i cursor : Nat} {m old : ByteStore}
    (span : base+len < 2^64) :
    AtStore base len capacity w x old i cursor m ↔
      WriteVisit base len capacity i cursor ∧ m = prefixStore base len w x i old := by
  constructor
  · intro run
    induction run with
    | start nz => exact ⟨.enter nz, rfl⟩
    | again prev jae ih =>
      exact ⟨.back ih.1 jae, by rw [ih.2,commit_next span ih.1]⟩
  · rintro ⟨visit,rfl⟩
    induction visit with
    | enter nz => exact .start nz
    | back prev jae ih =>
      rw [← commit_next span prev]
      exact .again ih jae

def Returned (base len capacity w x : Nat) (old out : ByteStore) : Prop :=
  (len = 0 ∧ out = old) ∨ ∃ i cursor m,
    AtStore base len capacity w x old i cursor m ∧
    min (len-1) (capacity-1) < (i+1)%2^64 ∧ len ≤ (i+1)%2^64 ∧
    out = commitByte w x i cursor m

/-- Characterization of all successful returns in the loop model. -/
theorem return_exact {base len capacity w x : Nat} {old out : ByteStore}
    (span : base+len < 2^64) (fits : len ≤ capacity) :
    Returned base len capacity w x old out ↔ out = prefixStore base len w x len old := by
  constructor
  · rintro (⟨rfl,rfl⟩ | ⟨i,cursor,m,run,exit,_,rfl⟩)
    · rfl
    · obtain ⟨visit,rfl⟩ := (cursor_prefix span).mp run
      rw [commit_next span visit, (write_bounds span fits visit).2 exit]
  · rintro rfl
    by_cases zero : len = 0
    · exact .inl ⟨zero,by rw [zero]; rfl⟩
    · have visit := write_exact span fits (show len-1<len by omega)
      have next : (len-1+1)%2^64 = len := by omega
      refine .inr ⟨_,_,_,(cursor_prefix span).mpr ⟨visit,rfl⟩,by omega,by omega,?_⟩
      rw [commit_next span visit,next]

theorem return_wire {base len capacity w x : Nat} {old out : ByteStore}
    (span : base+len < 2^64) (mode : (w = 2 ∧ capacity = 130) ∨ (w = 4 ∧ capacity = 132))
    (fits : len ≤ capacity) (run : Returned base len capacity w x old out) :
    windowBytes base len out = encode len x ∧
    (∀ p, p < base ∨ base+len ≤ p → out p = old p) := by
  rw [(return_exact span fits).mp run]
  exact ⟨write_wire mode fits _ _,fun _ away => write_frame (Nat.le_refl len) away old⟩

#print axioms commit_next
#print axioms cursor_prefix
#print axioms return_exact
#print axioms return_wire


#print axioms count_exact
#print axioms limb_byte
#print axioms emit_exact
#print axioms output_order
#print axioms deposits
#print axioms write_frame
#print axioms write_wire
#print axioms write_read
end Chord.C90.Trace.Ranges
