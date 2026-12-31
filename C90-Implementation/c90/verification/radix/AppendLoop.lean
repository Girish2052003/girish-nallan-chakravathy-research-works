import ByteMemory

namespace Chord.C90.Radix
open ChordWire Chord.ByteOps

/-- The two C inner loops share the same cursor. The remaining count is
    n-i-j. After j=m only the propagation branch is reachable. -/
def columns (a : Byte) (b : Bytes) (i : Nat) :
    Nat → Nat → Bytes → Byte → Bytes
  | 0, _, out, _ => out
  | k+1, j, out, c =>
    let d := lowRead out (i+j)
    let t := if j<b.length then a.val*(lowRead b j).val + d.val + c.val
             else d.val+c.val
    columns a b i k (j+1) (lowWrite out (i+j) (low t)) (carry t)

/-- The outer loop reads the original accumulator even after writing
    output digits. Its remaining count is n-i. -/
def runRows (acc b : Bytes) : Nat → Nat → Bytes → Bytes
  | 0, _, out => out
  | k+1, i, out =>
    let next := columns (lowRead acc i) b i (k+1) 0 out 0
    runRows acc b k (i+1) next

def appendBytes (m b : Nat) (acc : Bytes) (v : Nat) :=
  let initial := List.replicate (acc.length-m) (0 : Byte) ++ encode m v
  runRows acc (encode m b) acc.length 0 initial

variable {i j m v b : Nat} {acc : Bytes}

theorem propagate_frame (a : Byte) (mult pre ds : Bytes) (c : Byte)
    (done : mult.length≤j) (offset : i+j=pre.length) :
    columns a mult i ds.length j (pre ++ ds).reverse c =
      (pre ++ row a 0 c ds).reverse := by
  induction ds generalizing j pre c with
  | nil => simp [columns,row]
  | cons d ds ih =>
    let t := d.val+c.val
    have step := ih (j:=j+1) (pre ++ [low t]) (carry t) (by omega)
      (by simp only [List.length_append,List.length_singleton]; omega)
    simp only [List.append_assoc,List.singleton_append] at step
    rw [List.length_cons,columns,if_neg (by omega : ¬ j<mult.length),
        offset,low_read_here,low_write_here,row,exhausted]
    exact step

theorem product_frame (a : Byte) (used mult pre ds : Bytes) (c : Byte)
    (offset : i+used.length=pre.length) :
    columns a (used ++ mult).reverse i ds.length used.length (pre ++ ds).reverse c =
      (pre ++ row a (little mult) c ds).reverse := by
  induction mult generalizing used pre ds c with
  | nil =>
    apply propagate_frame
    · simp
    · exact offset
  | cons d mult ih =>
    cases ds with
    | nil => simp [columns,row]
    | cons x ds =>
      let t := a.val*d.val+x.val+c.val
      have step := ih (used ++ [d]) (pre ++ [low t]) ds (carry t)
        (by simp only [List.length_append,List.length_singleton]; omega)
      simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
      have source : used.length<(used ++ d::mult).reverse.length := by simp; omega
      have eq : mulAdd a (little (d::mult)) x c=t := by
        rw [mulAdd,(multiplier_digit d mult).1]
      rw [List.length_cons,columns,if_pos source,offset,low_read_here,low_read_here,
          low_write_here,row,eq,(multiplier_digit d mult).2]
      exact step

theorem row_frame (a : Byte) (b pre ds : Bytes) :
    columns a b pre.length ds.length 0 (pre ++ ds).reverse 0 =
      (pre ++ row a (decode b) 0 ds).reverse := by
  have work := product_frame (i:=pre.length) a [] b.reverse pre ds 0 rfl
  simpa only [List.nil_append,List.length_nil,List.reverse_reverse,little_reverse] using work

/-- The completed low output prefix stays fixed. Its length equals the
    number of input bytes already consumed, but its contents may differ. -/
theorem rows_frame (b used digits pre ds : Bytes)
    (offset : used.length=pre.length) (len : digits.length=ds.length) :
    runRows (used ++ digits).reverse b digits.length used.length (pre ++ ds).reverse =
      (pre ++ rows (decode b) digits ds).reverse := by
  induction digits generalizing used pre ds with
  | nil => simp [runRows,rows]
  | cons a digits ih =>
    cases ds with
    | nil => simp at len
    | cons x ds =>
      simp only [List.length_cons,Nat.succ.injEq] at len
      let t := mulAdd a (decode b) x 0
      have step := ih (used ++ [a]) (pre ++ [low t])
        (row a (decode b/256) (carry t) ds)
        (by simp [offset]) (by rw [row_length,len])
      simp only [List.length_append,List.length_singleton,List.append_assoc,
        List.singleton_append] at step
      have work := row_frame a b pre (x::ds)
      rw [← offset,List.length_cons,← len] at work
      rw [List.length_cons,runRows,low_read_here,work,row,rows]
      exact step

theorem run_rows_exact (acc b out : Bytes) (sizes : acc.length=out.length) :
    runRows acc b acc.length 0 out =
      (rows (decode b) acc.reverse out.reverse).reverse := by
  have work := rows_frame b [] acc.reverse [] out.reverse rfl (by simp [sizes])
  simpa only [List.nil_append,List.length_nil,List.reverse_reverse,List.length_reverse] using work

theorem append_buffer (b v : Nat) (acc : Bytes) (fit : m≤acc.length) :
    appendBytes m b acc v = bufferAppend m b acc v := by
  unfold appendBytes bufferAppend
  dsimp only
  apply run_rows_exact
  rw [List.length_append,List.length_replicate,length_encode,Nat.sub_add_cancel fit]

theorem append_model (fit : m≤acc.length) (base : b<256^m) (small : v<b) :
    appendBytes m b acc v = Chord.ByteOps.append b acc v := by
  rw [append_buffer b v acc fit,buffer_append fit base small]

theorem append_law (fit : m≤acc.length) (base : b<256^m) (small : v<b) :
    decode (appendBytes m b acc v)=(b*decode acc+v)%256^acc.length := by
  have room := Nat.pow_le_pow_right (by decide : 0<256) fit
  rw [append_model fit base small,append_value,Nat.mod_eq_of_lt (by omega : v<256^acc.length),Nat.add_comm]

theorem append_no_loss (fit : m≤acc.length) (base : b<256^m) (small : v<b)
    (room : b*decode acc+v<256^acc.length) :
    appendBytes m b acc v=encode acc.length (b*decode acc+v) := by
  rw [append_model fit base small,append_exact _ _ _ room]

#print axioms propagate_frame
#print axioms product_frame
#print axioms row_frame
#print axioms rows_frame
#print axioms run_rows_exact
#print axioms append_buffer
#print axioms append_model
#print axioms append_law
#print axioms append_no_loss
#print axioms columns
#print axioms runRows
#print axioms appendBytes
end Chord.C90.Radix
