import ActionWords

/-! Digit loop for ch_read after point.c masks the top digest byte.
    Each byte write is an OR into a disjoint interval of an existing
    limb. Indexing uses the number of already written low bytes. -/
namespace Chord.ActionLinks.Bytes
open Chord.Abscissa.Array Chord.C90.Limbs Chord.C90.ZWords Chord.C90.Montgomery

def packed : Digits → ℕ
  | [] => 0
  | b::bs => b*256^bs.length + packed bs

def topMask (bits len : ℕ) := 255 >>> (len*8+1-bits)

def masked (bits : ℕ) : Digits → Digits
  | [] => []
  | b::bs => (b &&& topMask bits (bs.length+1)) :: bs

variable {b m r j x i bits len : ℕ} {bs xs : Digits}

theorem packed_limit (ok : good 256 bs) : packed bs < 256^bs.length := by
  induction bs with
  | nil => simp [packed]
  | cons b bs ih =>
    simp only [good,List.forall_mem_cons] at ok
    rw [packed,List.length_cons,Nat.pow_succ,Nat.mul_comm _ 256]
    calc
      _ < (b+1)*256^bs.length := by rw [Nat.add_mul,Nat.one_mul]; exact Nat.add_lt_add_left (ih ok.2) _
      _ ≤ _ := Nat.mul_le_mul_right _ ok.1

theorem mask_eq (k : ℕ) (lo : 1 ≤ k) (hi : k ≤ 8) :
    (255 : ℕ) >>> k = 2^(8-k)-1 := by
  have cases : k=1 ∨ k=2 ∨ k=3 ∨ k=4 ∨ k=5 ∨ k=6 ∨ k=7 ∨ k=8 := by omega
  rcases cases with rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl <;> decide

theorem grouped (n : ℕ) : 256^n = (2:ℕ)^(n*8) := by
  rw [Nat.mul_comm,Nat.pow_mul]

theorem mask_shape (len : bs.length = (bits+7)/8) (pos : 0 < bits)
    (ok : good 256 bs) :
    (masked bits bs).length = bs.length ∧ good 256 (masked bits bs) ∧
    packed (masked bits bs) = packed bs % 2^(bits-1) := by
  cases bs with
  | nil => simp only [List.length_nil] at len; omega
  | cons b bs =>
    rw [List.length_cons] at len
    simp only [good,List.forall_mem_cons] at ok
    have low := packed_limit ok.2
    let j := (bs.length+1)*8+1-bits
    have lo : 1 ≤ j := by unfold j; omega
    have hi : j ≤ 8 := by unfold j; omega
    have trim : b &&& topMask bits (bs.length+1) = b%2^(8-j) := by
      unfold topMask
      rw [mask_eq j lo hi,Nat.and_two_pow_sub_one_eq_mod]
    simp only [masked,trim,List.length_cons,good,List.forall_mem_cons,packed]
    refine ⟨trivial,⟨lt_of_le_of_lt (Nat.mod_le _ _) ok.1,ok.2⟩,?_⟩
    have dim : 2^(bits-1) = 256^bs.length * 2^(8-j) := by
      rw [grouped,← Nat.pow_add,show bs.length*8+(8-j) = bits-1 by unfold j; omega]
    rw [dim,Nat.mod_mul,Nat.add_comm (b*_),Nat.add_mul_mod_self_right,
      Nat.mod_eq_of_lt low,Nat.add_mul_div_right _ _ (by positivity),
      Nat.div_eq_of_lt low,Nat.zero_add,Nat.add_comm,Nat.mul_comm (_%_)]

def inject (m r b x : ℕ) :=
  x ||| ((b <<< (r*8)) &&& (2^(m*8)-1))

theorem inject_exact (room : x < 256^r) (low : r < m) (byte : b < 256) :
    inject m r b x = b*256^r + x ∧ b*256^r + x < 256^m := by
  have fit : b*256^r + x < 256^m := by
    calc
      _ < (b+1)*256^r := by rw [Nat.add_mul,Nat.one_mul]; exact Nat.add_lt_add_left room _
      _ ≤ 256*256^r := Nat.mul_le_mul_right _ byte
      _ = 256^(r+1) := by rw [Nat.pow_succ,Nat.mul_comm]
      _ ≤ _ := Nat.pow_le_pow_right (by decide) low
  refine ⟨?_,fit⟩
  rw [grouped r,grouped m] at fit
  rw [grouped] at room
  rw [inject,Nat.shiftLeft_eq,Nat.and_two_pow_sub_one_eq_mod,
    Nat.mod_eq_of_lt (by omega : b*2^(r*8) < 2^(m*8)),grouped,Nat.mul_comm b,
    Nat.or_comm,← Nat.two_pow_add_eq_or_of_lt room]

def put (m r b : ℕ) : ℕ → Digits → Digits
  | _, [] => []
  | 0, x::xs => inject m r b x :: xs
  | i+1, x::xs => x :: put m r b i xs

theorem put_exact (valid : good (256^m) xs) (idx : j < xs.length)
    (room : number (256^m) xs < (256^m)^j * 256^r)
    (low : r < m) (byte : b < 256) :
    let out := put m r b j xs
    out.length=xs.length ∧ good (256^m) out ∧
    number (256^m) out = b*((256^m)^j*256^r) + number (256^m) xs := by
  induction xs generalizing j with
  | nil => simp at idx
  | cons x xs ih =>
    simp only [good,List.forall_mem_cons] at valid
    rw [number] at room
    cases j with
    | zero =>
      rw [Nat.pow_zero,Nat.one_mul] at room
      have step := inject_exact (show x < 256^r by omega) low byte
      simp only [put,step.1,List.length_cons,good,List.forall_mem_cons,number,
        Nat.pow_zero,Nat.one_mul]
      exact ⟨trivial,⟨step.2,valid.2⟩,Nat.add_assoc ..⟩
    | succ j =>
      rw [Nat.pow_succ',Nat.mul_assoc] at room
      have bound : number (256^m) xs < (256^m)^j*256^r := by
        apply Nat.lt_of_mul_lt_mul_left (a:=256^m)
        omega
      have tail := ih valid.2 (by simpa using idx) bound
      simp only [put,List.length_cons,good,List.forall_mem_cons,number,tail.1,tail.2.2]
      exact ⟨trivial,⟨valid.1,tail.2.1⟩,by rw [Nat.pow_succ]; ring⟩

/-- Suffix-first evaluation. The suffix length is i at this iteration
    because the C source reads in[len-1-i]. -/
def read (m cap : ℕ) : Digits → Digits
  | [] => List.replicate cap 0
  | b::bs =>
    let prev := read m cap bs
    if bs.length < cap*m then put m (bs.length%m) b (bs.length/m) prev else prev

theorem read_exact {cap : ℕ} (width : 0 < m) (space : bs.length ≤ cap*m)
    (ok : good 256 bs) :
    (read m cap bs).length = cap ∧ good (256^m) (read m cap bs) ∧
    number (256^m) (read m cap bs) = packed bs := by
  induction bs with
  | nil =>
    refine ⟨by simp [read],?_,initialized _ _⟩
    intro x h
    rw [(List.mem_replicate.mp h).2]
    exact Nat.pow_pos (by decide)
  | cons b bs ih =>
    simp only [good,List.forall_mem_cons] at ok
    have idx : bs.length < cap*m := by simpa using space
    have tail := ih idx.le ok.2
    have fit : bs.length/m < (read m cap bs).length := by
      rw [tail.1]
      exact (Nat.div_lt_iff_lt_mul width).mpr idx
    have exp : (256^m)^(bs.length/m)*256^(bs.length%m) = 256^bs.length := by
      rw [← Nat.pow_mul,← Nat.pow_add,Nat.div_add_mod]
    have w := put_exact tail.2.1 fit
      (by rw [exp,tail.2.2]; exact packed_limit ok.2) (Nat.mod_lt _ width) ok.1
    rw [read,if_pos idx]
    exact ⟨w.1.trans tail.1,w.2.1,by rw [w.2.2,exp,tail.2.2,packed]⟩

#print axioms packed_limit
#print axioms mask_eq
#print axioms grouped
#print axioms mask_shape
#print axioms inject_exact
#print axioms put_exact
#print axioms read_exact
end Chord.ActionLinks.Bytes
