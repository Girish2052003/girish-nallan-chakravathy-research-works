import Refinement

/-! Composition of finite traces for direct calls, recursion and tail jumps.
The abstract next state of a caller summarizes the entire invocation.
A separate child execution supplies the nested events. -/
namespace Chord.C90.Trace

abbrev Signature := Nat → Nat

def linked (sig : Signature) (a : Arc) : Bool :=
  if a.callee = 0 then true else subset (sig a.callee) a.observe

theorem links_append {sig : Signature} {x y : List Arc}
    (h : x.all (linked sig) = true) (k : y.all (linked sig) = true) :
    (x++y).all (linked sig) = true := by
  rw [List.all_append,h,k]
  rfl

structure Body (sig : Signature) where
  start : Nat
  graph : List Arc
  checked : graph.all valid = true
  links : graph.all (linked sig) = true

structure Library where
  signature : Signature
  code : Nat → Body signature

def Library.entry (p : Library) (symbol : Nat) : Vertex :=
  ⟨(p.code symbol).start,p.signature symbol⟩

structure Job where
  symbol : Nat
  context : Nat

structure Protocol where
  public : Job → Public
  childContext : Job → Nat → Nat → Store → Nat

def request (e : Protocol) (j : Job) (t : Nat) (a : Arc) (x : Store) : Job :=
  ⟨a.callee,e.childContext j t a.src.pc (project a.observe x)⟩

/-- RSP atoms 21, 22 and 23 hold bits 0..7, 8..15 and 16..63.
    A normal CALL pushes an eight-byte return address. A tail transfer
    leaves RSP unchanged. The other argument registers pass unchanged. -/
def enter (tail : Bool) (x : Store) : Store :=
  let rsp := x 21 + 256*x 22 + 65536*x 23
  let next := (rsp + 2^64 - 8) % 2^64
  if tail then x else
    fun i => if i=21 then next%256 else if i=22 then next/256%256
             else if i=23 then next/65536 else x i

structure Runtime (σ : Type) where
  machine : Job → Machine σ
  child : Job → Nat → σ → Option (Job × σ)

variable {σ τ : Type}

/-- Ordinary external calls are summarized in the local machine. Every
    represented library call requires an actual child at its ABI entry. -/
def Route (p : Library) (e : Protocol) (r : Runtime σ)
    (j : Job) (t : Nat) (a : Arc) (x : σ) :=
  match r.child j t x with
  | none => a.callee = 0
  | some (u,z) =>
    a.callee ≠ 0 ∧ u = request e j t a ((r.machine j).view x) ∧
    (r.machine u).admissible 0 z ∧ (r.machine u).pc z = (p.entry u.symbol).pc ∧
    agree (p.signature a.callee) ((r.machine u).view z)
      (enter a.tailTransfer (project (p.signature a.callee) ((r.machine j).view x)))

def Implements (p : Library) (e : Protocol) (r : Runtime σ) :=
  ∀ j, Models (r.machine j) (p.code j.symbol).graph (e.public j) ∧
    ∀ t a x, a ∈ (p.code j.symbol).graph →
      (r.machine j).admissible t x → (r.machine j).pc x = a.src.pc →
      Route p e r j t a x

structure Related (r : Runtime σ) (s : Runtime τ) (j : Job)
    (t : Nat) (v : Vertex) (x : σ) (y : τ) : Prop where
  left : (r.machine j).admissible t x
  right : (s.machine j).admissible t y
  pcLeft : (r.machine j).pc x = v.pc
  pcRight : (s.machine j).pc y = v.pc
  inputs : agree v.known ((r.machine j).view x) ((s.machine j).view y)

def Paired (p : Library) (r : Runtime σ) (s : Runtime τ) :
    Option (Job × σ) → Option (Job × τ) → Prop
  | none,none => True
  | some (u,x),some (v,y) => u = v ∧ Related r s u 0 (p.entry u.symbol) x y
  | _,_ => False

variable {p : Library} {e : Protocol} {r : Runtime σ} {s : Runtime τ}
  {j : Job} {a : Arc} {x : σ} {y : τ} {t : Nat}

theorem route_agree (pass : valid a = true) (link : linked p.signature a = true)
    (left : Route p e r j t a x) (right : Route p e s j t a y)
    (same : Related r s j t a.src x y) :
    Paired p r s (r.child j t x) (s.child j t y) := by
  simp only [valid,Bool.and_eq_true] at pass
  have observed := project_same pass.1.1.1 same.inputs
  unfold Route at left right
  cases h : r.child j t x with
  | none =>
    rw [h] at left
    cases k : s.child j t y with
    | none => trivial
    | some v => rw [k] at right; exact False.elim (right.1 left)
  | some u =>
    obtain ⟨u,z⟩ := u
    rw [h] at left
    cases k : s.child j t y with
    | none => rw [k] at right; exact False.elim (left.1 right)
    | some w =>
      obtain ⟨v,q⟩ := w
      rw [k] at right
      obtain ⟨internal,ls,lad,lpc,le⟩ := left
      obtain ⟨_,rs,rad,rpc,re⟩ := right
      rw [linked,if_neg internal] at link
      have args := project_same (a:=p.signature a.callee)
        (b:=a.observe) link (fun i bit => same.inputs i (bit_member pass.1.1.1 bit))
      have eq : u=v := by rw [ls,rs,request,request,observed]
      clear rs
      subst v
      refine ⟨rfl,lad,rad,lpc,rpc,?_⟩
      intro i hi
      have which : u.symbol = a.callee := by rw [ls]; rfl
      change (p.signature u.symbol).testBit i = true at hi
      rw [which] at hi
      rw [le i hi,re i hi,args]

theorem local_step (left : Implements p e r) (right : Implements p e s)
    (mem : a ∈ (p.code j.symbol).graph) (same : Related r s j t a.src x y)
    (jump : ((r.machine j).event t x).nextPC = a.dst.pc) :
    (r.machine j).event t x = (s.machine j).event t y ∧
    Related r s j (t+1) a.dst ((r.machine j).next t x) ((s.machine j).next t y) ∧
    Paired p r s (r.child j t x) (s.child j t y) := by
  have pass := List.all_eq_true.mp (p.code j.symbol).checked a mem
  have link := List.all_eq_true.mp (p.code j.symbol).links a mem
  have routes := route_agree pass link
    ((left j).2 _ _ _ mem same.left same.pcLeft)
    ((right j).2 _ _ _ mem same.right same.pcRight) same
  obtain ⟨le,lc⟩ := (left j).1 t a x mem same.left same.pcLeft
  obtain ⟨re,rc⟩ := (right j).1 t a y mem same.right same.pcRight
  obtain ⟨emitted,post⟩ :=
    forward (e.public j) (fun _ _ => id) (fun _ _ => id) t a pass _ _ same.inputs
  have head := le.trans (emitted.trans re.symm)
  have branch : ((s.machine j).event t y).nextPC = a.dst.pc := head ▸ jump
  obtain ⟨lx,lp,ls⟩ := lc jump
  obtain ⟨ry,rp,rs⟩ := rc branch
  have l := projection_follows pass lp ls
  have h := projection_follows pass rp rs
  exact ⟨head,⟨lx,ry,jump,branch,fun i b => (l i b).trans ((post i b).trans (h i b).symm)⟩,routes⟩

#print axioms links_append
#print axioms route_agree
#print axioms local_step
end Chord.C90.Trace
