import Buffer

/-! Indexed little-endian scans of the physical big-endian byte buffers.
    Indices are in bytes. lowRead and lowWrite use n-1-i, as in chord.c. -/
namespace Chord.C90.Radix
open ChordWire Chord.ByteOps

def readAt (xs : Bytes) (i : Nat) := (xs[i]?).getD 0
def lowRead (xs : Bytes) (i : Nat) := readAt xs (xs.length-1-i)
def lowWrite (xs : Bytes) (i : Nat) (x : Byte) := xs.set (xs.length-1-i) x

theorem read_here (pre : Bytes) (d : Byte) (ds : Bytes) :
    readAt (pre ++ d::ds) pre.length=d := by
  induction pre <;> simp_all [readAt]

theorem write_here (pre : Bytes) (d v : Byte) (ds : Bytes) :
    (pre ++ d::ds).set pre.length v=pre ++ v::ds := by
  induction pre <;> simp_all

theorem physical_index (pre : Bytes) (d : Byte) (ds : Bytes) :
    (pre ++ d::ds).reverse.length-1-pre.length=ds.reverse.length := by
  simp only [List.length_reverse,List.length_append,List.length_cons]
  omega

theorem low_read_here (pre : Bytes) (d : Byte) (ds : Bytes) :
    lowRead (pre ++ d::ds).reverse pre.length=d := by
  rw [lowRead,physical_index,List.reverse_append,List.reverse_cons,List.append_assoc,
      List.singleton_append,read_here]

theorem low_write_here (pre : Bytes) (d v : Byte) (ds : Bytes) :
    lowWrite (pre ++ d::ds).reverse pre.length v=(pre ++ v::ds).reverse := by
  rw [lowWrite,physical_index,List.reverse_append,List.reverse_cons,List.append_assoc,
      List.singleton_append,write_here,List.reverse_append,List.reverse_cons,
      List.append_assoc,List.singleton_append]

/-- At each step of the merged loop there is one destination. The source
    index is required only before the multiplier has been exhausted. -/
theorem indices {i j m n : Nat} (inside : i+j<n) :
    i<n ∧ j<n ∧ n-1-i<n ∧ n-1-i-j<n ∧ n-1-i-j=n-1-(i+j) ∧
    (j<m → m-1-j<m) ∧ i+(j+1)≤n := by omega

/-- The first loop advances exactly min(m, n-i) positions. Once j=m,
    all remaining iterations necessarily use carry propagation. -/
theorem split_at_multiplier {n m i j : Nat} (row : i≤n) :
    (j<m ∧ i+j<n ↔ j<min m (n-i)) ∧
    (min m (n-i)≤j ∧ i+j<n ↔ m≤j ∧ i+j<n) ∧
    min m (n-i) + (n-i-min m (n-i))=n-i ∧
    (m≤j → ∀ k, j≤k → ¬ k<m) := by
  refine ⟨by omega,by omega,by omega,?_⟩
  intro _ _ _
  omega

theorem shifts (t : Nat) (ok : t≤65535) :
    (low t).val=t%256 ∧ (carry t).val=t >>> 8 ∧ t >>> 8 < 256 := by
  rw [Nat.shiftRight_eq_div_pow]
  change t%256=t%256 ∧ (t/256)%256=t/256 ∧ t/256<256
  exact ⟨rfl,Nat.mod_eq_of_lt (by omega),by omega⟩

theorem column_sum (a d x c : Byte) :
    a.val*d.val+x.val+c.val ≤ 65535 ∧
    a.val*d.val+x.val+c.val = mulAdd a (little [d]) x c := by
  have eq : a.val*d.val+x.val+c.val=mulAdd a (little [d]) x c := by
    rw [mulAdd,(multiplier_digit d []).1]
  exact ⟨eq ▸ tight a (little [d]) x c,eq⟩

#print axioms read_here
#print axioms write_here
#print axioms physical_index
#print axioms low_read_here
#print axioms low_write_here
#print axioms indices
#print axioms split_at_multiplier
#print axioms shifts
#print axioms column_sum
#print axioms readAt
#print axioms lowRead
#print axioms lowWrite
end Chord.C90.Radix
