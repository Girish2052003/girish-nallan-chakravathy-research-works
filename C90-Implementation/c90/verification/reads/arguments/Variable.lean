import Arguments

/-! Case-wise capacities for variable-length pointer parameters.
A supplied subwindow may subsequently be the source of another call. -/
namespace Chord.C90.Trace.Arguments

structure Offer where
  source : Nat
  pc : Nat
  target : Nat
  index : Nat
  parent : Option Nat
  region : Span
  part : Span
  start : Nat
  length : Nat

def permitted (a : Offer) :=
  decide (a.region.lo ≤ a.part.lo ∧ a.part.lo ≤ a.start ∧
          0 < a.length ∧ a.start+a.length ≤ a.part.hi ∧ a.part.hi ≤ a.region.hi)

def HasCap (available : Available) (base n : Nat) :=
  ∀ j, j < n → available (base+j) ∧ base+j < 2^64

theorem transfer {available : Available} {a : Offer} {base : Nat}
    (pass : permitted a = true) (cover : FrameLive available base a.region) :
    HasCap available ((base+a.start)%2^64) a.length := by
  intro j hj
  simp only [permitted,decide_eq_true_eq] at pass
  have inside := cover (a.start+j) (by unfold Inside; omega)
  rw [Nat.mod_eq_of_lt (by omega),Nat.add_assoc]
  exact inside

inductive Capacity (offers : List Offer) (available : Available) :
    Nat → Nat → Nat → Nat → Prop where
  | input {fn arg start n : Nat} (valid : HasCap available start n) :
      Capacity offers available fn arg start n
  | frame {a : Offer} {base : Nat} (site : a ∈ offers) (localArea : a.parent = none)
      (room : FrameLive available base a.region) :
      Capacity offers available a.target a.index ((base+a.start)%2^64) a.length
  | forward {a : Offer} {base n k : Nat} (site : a ∈ offers)
      (arg : a.parent = some k) (enough : a.region.hi ≤ n)
      (before : Capacity offers available a.source k base n) :
      Capacity offers available a.target a.index ((base+a.start)%2^64) a.length

def Supported (offers : List Offer) :=
  ∀ available fn arg base n,
    Capacity offers available fn arg base n → HasCap available base n

theorem supports {offers : List Offer}
    (pass : offers.all permitted = true) : Supported offers := by
  intro available fn arg base n extent
  induction extent with
  | input valid => exact valid
  | frame site localArea room =>
    exact transfer (List.all_eq_true.mp pass _ site) room
  | forward site arg size before ih =>
    refine transfer (List.all_eq_true.mp pass _ site) ?_
    intro j inRange
    exact ih _ (Nat.lt_of_lt_of_le inRange.2 size)

theorem from_fixed {forms : Forms} {available : Available} {fn k : Nat}
    {args : Args} (live : Live forms available fn args) (offers : List Offer) :
    Capacity offers available fn k (args k) (width forms fn k) :=
  Capacity.input (live k)

structure SizedUse where
  ref : Use
  required : Nat

def sizedOK (u : SizedUse) :=
  decide (u.ref.first ≤ u.ref.last ∧ 0 < u.ref.bytes ∧
          u.ref.last + u.ref.bytes ≤ u.required)

def VariableReads (offers : List Offer) (uses : List SizedUse) :=
  ∀ u ∈ uses, ∀ available base n,
    Capacity offers available u.ref.fn u.ref.index base n →
    u.required ≤ n →
    ∀ off, u.ref.first ≤ off → off ≤ u.ref.last →
    ∀ b, b < u.ref.bytes →
      available (base+off+b) ∧ (base+off+b)%2^64 = base+off+b

theorem variable_reads {offers : List Offer} {uses : List SizedUse}
    (calls : Supported offers) (pass : uses.all sizedOK = true) :
    VariableReads offers uses := by
  intro u mem available base n supplied enough off lo hi b fits
  have size := List.all_eq_true.mp pass u mem
  simp only [sizedOK,decide_eq_true_eq] at size
  have result := calls _ _ _ _ _ supplied (off+b) (by omega)
  rw [Nat.add_assoc]
  exact ⟨result.1,Nat.mod_eq_of_lt result.2⟩

#print axioms transfer
#print axioms supports
#print axioms from_fixed
#print axioms variable_reads
end Chord.C90.Trace.Arguments
