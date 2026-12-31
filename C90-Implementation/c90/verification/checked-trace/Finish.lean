import Std

/-! Local model of the three optimized inlined finish loops. -/
namespace Chord.C90.CheckedTrace

abbrev Status := BitVec 32
abbrev Byte := BitVec 8

def ok (status : Status) : Status := if status = 0 then 1 else 0
def mask (status : Status) : Byte := (0#32 - ok status).setWidth 8
def keep (status : Status) (b : Byte) := b &&& mask status

/-- TEST EAX,EAX and SETE AL, then TEST AL,AL and CMOVE EDX,ECX
    with ECX zero and EDX the zero-extended input byte. -/
def al (status : Status) : Byte := if status &&& status = 0 then 1 else 0

def selected (status : Status) (b : Byte) : Byte :=
  let edx : Status := b.setWidth 32
  let zf := (al status &&& al status) = 0
  ((if zf then 0#32 else edx) : Status).setWidth 8

theorem return_exact (status : Status) :
    (al status).setWidth 32 = ok status := by
  by_cases h : status=0#32 <;> simp [al,ok,h]

theorem selected_exact (status : Status) (b : Byte) :
    selected status b = keep status b := by
  by_cases h : status=0#32 <;> simp [selected,al,keep,mask,ok,h]

  exact BitVec.and_allOnes.symm

theorem failure_zero (status : Status) (failed : status ≠ 0#32) (b : Byte) :
    selected status b = 0 := by
  simp [selected,al,failed]

theorem success_keep (b : Byte) : selected 0 b = b := by
  simp [selected,al]

structure Visit where
  load : Nat
  store : Nat
  taken : Bool

def visits : Nat → Nat → List Visit
  | _,0 => []
  | start,n+1 => ⟨start,start,decide (n ≠ 0)⟩ :: visits (start+1) n

theorem visits_length (start n : Nat) : (visits start n).length = n := by
  induction n generalizing start <;> simp [visits, *]

/-- An empty unread buffer cannot supply another byte. Otherwise model
    the post-increment, the memory write at RBX-1, and CMP RBX,RSI / JNE.
    An early stop would return a strictly shorter result. -/
def loop (status : Status) (stop : Nat) :
    Nat → List Byte → Option (List Byte × List Visit)
  | _,[] => none
  | start,b::bs =>
    let next := (start+1) % 2^64
    let take := decide (next ≠ stop)
    let e : Visit := ⟨start,(next+2^64-1)%2^64,take⟩
    if take then
      (loop status stop next bs).map (fun r => (selected status b :: r.1,e :: r.2))
    else some ([selected status b],[e])

theorem loop_exact (status : Status) (input : List Byte) (start : Nat)
    (nonempty : input ≠ []) (room : start + input.length < 2^64) :
    loop status (start+input.length) start input =
      some (input.map (keep status), visits start input.length) := by
  induction input generalizing start with
  | nil => contradiction
  | cons b bs ih =>
    rw [List.length_cons] at room
    have next : (start+1)%2^64=start+1 := Nat.mod_eq_of_lt (by omega)
    have dst : (start+1+2^64-1)%2^64 = start := by
      rw [show start+1+2^64-1=start+2^64 by omega,Nat.add_mod_right,Nat.mod_eq_of_lt (by omega)]
    rw [loop,next,dst,List.length_cons,visits,List.map_cons,selected_exact]
    cases bs with
    | nil => simp [visits]
    | cons h t =>
      have bound : start+1+(h::t).length < 2^64 := by omega
      have jump : start+1 ≠ start+((h::t).length+1) := by simp
      have endEq : start+((h::t).length+1)=start+1+(h::t).length := by omega
      rw [decide_eq_true jump,if_pos rfl,endEq,ih _ (by simp) bound]
      simp

theorem status_independent (capacity start : Nat)
    (allowed : capacity = 195 ∨ capacity = 530 ∨ capacity = 32)
    (room : start + capacity < 2^64) (a b : Status) (xs ys : List Byte)
    (lx : xs.length = capacity) (ly : ys.length = capacity) :
    let stop := start+capacity
    (loop a stop start xs).map Prod.snd = (loop b stop start ys).map Prod.snd ∧
    (loop a stop start xs).map Prod.snd = some (visits start capacity) ∧
    (visits start capacity).length = capacity := by
  have pos : 0 < capacity := by omega
  have left := loop_exact a xs start (by intro h; rw [h] at lx; simp at lx; omega) (by omega)
  have right := loop_exact b ys start (by intro h; rw [h] at ly; simp at ly; omega) (by omega)
  rw [lx] at left
  rw [ly] at right
  simp [left,right,visits_length]

#print axioms return_exact
#print axioms selected_exact
#print axioms failure_zero
#print axioms success_keep
#print axioms visits_length
#print axioms loop_exact
#print axioms status_independent
end Chord.C90.CheckedTrace
